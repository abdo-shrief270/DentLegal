import 'dart:async';
import 'dart:typed_data';

import 'package:dl_core/api/api_config.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../clinics/presentation/clinic_providers.dart' show dcApiClientProvider;
import '../../patients/domain/patient.dart';
import '../data/fake_ocr_repository.dart';
import '../data/http_ocr_repository.dart';
import '../data/sheet_image_processor.dart';
import '../data/sheet_picker.dart';
import '../domain/image_prep.dart';
import '../domain/ocr_models.dart';
import '../domain/ocr_poller.dart';

part 'ocr_providers.g.dart';

@Riverpod(keepAlive: true)
OcrRepository ocrRepository(Ref ref) => ApiConfig.useRealApi ? HttpOcrRepository(ref.watch(dcApiClientProvider)) : FakeOcrRepository();

@Riverpod(keepAlive: true)
SheetPicker sheetPicker(Ref ref) => const DeviceSheetPicker();

@Riverpod(keepAlive: true)
SheetImageProcessor sheetImageProcessor(Ref ref) => const SheetImageProcessor();

@Riverpod(keepAlive: true)
OcrPoller ocrPoller(Ref ref) => OcrPoller(ref.watch(ocrRepositoryProvider));

/// Why a picked file was refused before upload.
enum SheetPickError { unreadable, tooLarge, failed }

/// The steps of the examination-sheet reading (plan §7): source → crop → reading → review (with the duplicate
/// check) → confirm. «Enter manually» is open from every step.
sealed class OcrStep {
  const OcrStep();
}

class OcrChooseSource extends OcrStep {
  const OcrChooseSource([this.error]);
  final SheetPickError? error;
}

/// The picked file is being turned into the working copy.
class OcrLoadingImage extends OcrStep {
  const OcrLoadingImage();
}

class OcrCropping extends OcrStep {
  const OcrCropping(this.working, {this.busy = false});
  final SheetImage working;

  /// The upload copy is being made.
  final bool busy;
}

class OcrReading extends OcrStep {
  const OcrReading(this.upload, this.progress);
  final SheetImage upload;
  final OcrProgress progress;
}

class OcrReviewing extends OcrStep {
  const OcrReviewing(this.upload, this.job);
  final SheetImage upload;
  final OcrJob job;
}

/// The patient is created or linked; the reading is being confirmed (or the confirm failed: [error]).
class OcrConfirming extends OcrStep {
  const OcrConfirming(this.upload, this.job, this.patientId, this.values, {this.error});
  final SheetImage upload;
  final OcrJob job;
  final String patientId;
  final NewPatient values;
  final Object? error;
}

class OcrManual extends OcrStep {
  const OcrManual();
}

class OcrDone extends OcrStep {
  const OcrDone(this.result);
  final IdentityResult result;
}

/// The examination-sheet flow. Images live only in this state (memory) and go when the flow's screen closes.
@riverpod
class OcrFlow extends _$OcrFlow {
  @override
  OcrStep build() {
    ref.onDispose(() => _poll?.cancel());
    return const OcrChooseSource();
  }

  StreamSubscription<OcrProgress>? _poll;
  SheetImage? _working;

  Future<void> pick(SheetSource source) async {
    final Uint8List? bytes;
    try {
      bytes = await ref.read(sheetPickerProvider).pick(source);
    } on Object {
      if (ref.mounted) state = const OcrChooseSource(SheetPickError.failed);
      return;
    }
    if (bytes == null || !ref.mounted) return;
    await useImage(bytes);
  }

  /// A picked file → the crop screen.
  Future<void> useImage(Uint8List bytes) async {
    state = const OcrLoadingImage();
    try {
      final working = await ref.read(sheetImageProcessorProvider).working(bytes);
      if (!ref.mounted) return;
      _working = working;
      state = OcrCropping(working);
    } on SheetImageTooLarge {
      if (ref.mounted) state = const OcrChooseSource(SheetPickError.tooLarge);
    } on Object {
      if (ref.mounted) state = const OcrChooseSource(SheetPickError.unreadable);
    }
  }

  /// From the crop screen: make the upload copy, then send it.
  Future<void> upload(SheetEdit edit) async {
    final working = _working;
    if (working == null) return;
    state = OcrCropping(working, busy: true);
    final SheetImage upload;
    try {
      upload = await ref.read(sheetImageProcessorProvider).forUpload(working.bytes, edit);
    } on SheetImageTooLarge {
      if (ref.mounted) state = const OcrChooseSource(SheetPickError.tooLarge);
      return;
    } on Object {
      if (ref.mounted) state = const OcrChooseSource(SheetPickError.unreadable);
      return;
    }
    if (!ref.mounted) return;
    read(upload);
  }

  /// Sends [upload] and follows its job. Also the «try again» of a failed reading (a new job).
  void read(SheetImage upload) {
    _poll?.cancel();
    state = OcrReading(upload, const OcrUploading());
    _poll = ref.read(ocrPollerProvider).run(upload.bytes).listen((progress) {
      if (!ref.mounted) return;
      state = progress is OcrCompleted ? OcrReviewing(upload, progress.job) : OcrReading(upload, progress);
    });
  }

  /// Back to the crop screen with the same photo.
  void backToCrop() {
    _poll?.cancel();
    final working = _working;
    state = working == null ? const OcrChooseSource() : OcrCropping(working);
  }

  /// Another photo.
  void retake() {
    _poll?.cancel();
    _working = null;
    state = const OcrChooseSource();
  }

  /// «Enter manually instead»: the same form, empty, with the duplicate check; nothing read is used.
  void manual() {
    _poll?.cancel();
    _working = null;
    state = const OcrManual();
  }

  /// The patient was created or linked from the review: confirm the reading with the fields the user changed.
  Future<void> resolved(String patientId, NewPatient values) async {
    final current = state;
    switch (current) {
      case OcrManual():
        state = OcrDone(IdentityResult(patientId: patientId, identitySource: IdentitySource.manual, idDocumentChecked: values.idDocumentChecked));
      case OcrReviewing(:final upload, :final job):
        await _confirm(OcrConfirming(upload, job, patientId, values));
      case OcrConfirming():
        await _confirm(OcrConfirming(current.upload, current.job, current.patientId, current.values));
      default:
        break;
    }
  }

  /// The confirm failed and the user goes on without it: the patient exists; the reading isn't linked.
  void continueWithoutConfirm() {
    final current = state;
    if (current is! OcrConfirming) return;
    state = OcrDone(IdentityResult(patientId: current.patientId, identitySource: IdentitySource.manual, idDocumentChecked: current.values.idDocumentChecked));
  }

  Future<void> _confirm(OcrConfirming step) async {
    state = step;
    try {
      await ref.read(ocrRepositoryProvider).confirm(step.job.id, patientId: step.patientId, correctedFields: correctedFields(step.job.fields, step.values));
      if (!ref.mounted) return;
      state = OcrDone(
        IdentityResult(patientId: step.patientId, ocrJobId: step.job.id, identitySource: IdentitySource.ocr, idDocumentChecked: step.values.idDocumentChecked),
      );
    } on Object catch (e) {
      if (!ref.mounted) return;
      state = OcrConfirming(step.upload, step.job, step.patientId, step.values, error: e);
    }
  }
}
