import 'package:dl_core/api/api_config.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../cases/domain/case_models.dart';
import '../../cases/presentation/cases_providers.dart';
import '../data/device_document_picker.dart';
import '../data/fake_document_picker.dart';
import '../domain/document_picker.dart';

part 'wizard_controller.freezed.dart';
part 'wizard_controller.g.dart';

@Riverpod(keepAlive: true)
DocumentPicker documentPicker(Ref ref) => ApiConfig.useRealApi ? DeviceDocumentPicker() : FakeDocumentPicker();

@freezed
abstract class WizardState with _$WizardState {
  const factory WizardState({
    @Default(1) int step,
    @Default(CaseType.complaint) CaseType caseType,
    @Default('المديرية العامة للشؤون الصحية بمحافظة جدة') String authority,
    @Default('') String complaintNo,
    DateTime? receivedOn,
    @Default('') String title,
    @Default('') String procedure,
    DateTime? procedureDate,
    @Default('') String patientCode,
    @Default(ClaimType.compensation) ClaimType claimType,
    @Default('') String facts,
    @Default([]) List<CaseDocument> documents,
    @Default(false) bool picking,
    @Default(false) bool confirmAccuracy,
    @Default(false) bool confirmProcessing,
    @Default(false) bool submitting,

    /// Set once the case exists on the server: a retry after a failed upload continues with it instead of
    /// creating a second case.
    String? caseId,

    /// Local ids of the files already uploaded to [caseId].
    @Default(<String>{}) Set<String> uploaded,

    /// The file whose upload failed last.
    String? failedDocumentId,
  }) = _WizardState;

  const WizardState._();

  static final _idOrPhone = RegExp(r'(?<!\d)([12]\d{9}|(?:\+?966|0)?5\d{8})(?!\d)');

  /// Warns when the facts look like they contain a national ID or a phone number (FR-2.2).
  bool get factsContainIdentifier => _idOrPhone.hasMatch(facts);

  /// Created on the server: the details can no longer change, only files can be added.
  bool get created => caseId != null;

  int get pendingUploads => documents.where((d) => !uploaded.contains(d.id)).length;

  bool get stepValid => switch (step) {
    1 => authority.trim().isNotEmpty && complaintNo.trim().isNotEmpty,
    2 => title.trim().length >= 5 && procedure.trim().isNotEmpty && patientCode.trim().isNotEmpty && facts.trim().length >= 20,
    3 => documents.isNotEmpty,
    _ => confirmAccuracy && confirmProcessing,
  };
}

@riverpod
class WizardController extends _$WizardController {
  @override
  WizardState build() => const WizardState();

  void update(WizardState Function(WizardState s) change) => state = change(state);

  void next() => state = state.copyWith(step: (state.step + 1).clamp(1, 4));

  /// After the case is created, the details steps are closed: going back stops at the files.
  void back() => state = state.copyWith(step: (state.step - 1).clamp(state.created ? 3 : 1, 4));

  Future<void> pick(PickSource source) async {
    state = state.copyWith(picking: true);
    try {
      final doc = await ref.read(documentPickerProvider).pick(source);
      if (!ref.mounted) return;
      if (doc != null) {
        // The wizard asks for the complaint letter first: the first file is it unless the picker knows better.
        final kind = state.documents.isEmpty && doc.kind == DocumentKind.other ? DocumentKind.complaintLetter : doc.kind;
        state = state.copyWith(
          documents: [
            ...state.documents,
            doc.copyWith(kind: kind),
          ],
        );
      }
    } finally {
      if (ref.mounted) state = state.copyWith(picking: false);
    }
  }

  /// Uploaded files stay: they are on the server already.
  void removeDocument(String id) {
    if (state.uploaded.contains(id)) return;
    state = state.copyWith(
      documents: state.documents.where((d) => d.id != id).toList(),
      failedDocumentId: state.failedDocumentId == id ? null : state.failedDocumentId,
    );
  }

  /// Creates the case (once), uploads the files not yet sent, then starts the analysis; returns the case id.
  /// On a weak network it stops at the file that failed; calling it again resumes from there.
  Future<String> submit() async {
    state = state.copyWith(submitting: true, failedDocumentId: null);
    try {
      final repo = ref.read(casesRepositoryProvider);
      var caseId = state.caseId;
      if (caseId == null) {
        final now = DateTime.now();
        final created = await repo.createCase(
          NewCaseInput(
            caseType: state.caseType,
            authority: state.authority.trim(),
            complaintNo: state.complaintNo.trim(),
            receivedOn: state.receivedOn ?? now,
            title: state.title.trim(),
            procedure: state.procedure.trim(),
            procedureDate: state.procedureDate ?? now,
            patientCode: state.patientCode.trim(),
            claimType: state.claimType,
            facts: state.facts.trim(),
          ),
        );
        caseId = created.id;
        ref.invalidate(casesListProvider);
        if (!ref.mounted) return caseId;
        state = state.copyWith(caseId: caseId);
      }
      for (final doc in state.documents) {
        if (state.uploaded.contains(doc.id)) continue;
        try {
          await repo.uploadDocument(caseId, doc);
        } on Object {
          if (ref.mounted) state = state.copyWith(failedDocumentId: doc.id);
          rethrow;
        }
        if (!ref.mounted) return caseId;
        state = state.copyWith(uploaded: {...state.uploaded, doc.id});
      }
      await repo.startAnalysis(caseId);
      ref.invalidate(casesListProvider);
      return caseId;
    } finally {
      if (ref.mounted) state = state.copyWith(submitting: false);
    }
  }
}
