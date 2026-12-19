import 'dart:typed_data';

import 'package:dental_consent/core/theme/consent_theme.dart';
import 'package:dental_consent/features/ocr/data/sheet_image_processor.dart';
import 'package:dental_consent/features/ocr/data/sheet_picker.dart';
import 'package:dental_consent/features/ocr/domain/ocr_models.dart';
import 'package:dental_consent/features/ocr/presentation/ocr_flow_page.dart';
import 'package:dental_consent/features/ocr/presentation/ocr_providers.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dental_consent/features/patients/presentation/patient_providers.dart';
import 'package:dental_consent/features/patients/presentation/patient_routes.dart';
import 'package:dental_consent/l10n/app_localizations.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/connectivity/connectivity.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';
import 'support/scripted_ocr.dart';
import 'support/scripted_patients.dart';

/// A synthetic sheet: white, 300 × 400.
final _sheet = Uint8List.fromList(img.encodePng(img.Image(width: 300, height: 400)..clear(img.ColorRgb8(250, 250, 250))));

class _Picker implements SheetPicker {
  _Picker(this.bytes);
  Uint8List? bytes;
  int picks = 0;

  @override
  List<SheetSource> get sources => const [SheetSource.file];

  @override
  Future<Uint8List?> pick(SheetSource source) async {
    picks++;
    return bytes;
  }
}

/// The examination-sheet flow: capture → crop → reading → review (gate on uncertain and unread fields) → duplicate
/// check → create or link → confirm (corrected fields) → the result; the failure states and the manual fallback.
void main() {
  late ScriptedOcr ocr;
  late ScriptedPatients patients;
  late _Picker picker;

  setUp(() {
    ocr = ScriptedOcr();
    patients = ScriptedPatients()..matchAnswer = const PatientMatch();
    picker = _Picker(_sheet);
  });

  List<Object> overrides() => [
    ocrRepositoryProvider.overrideWithValue(ocr),
    patientRepositoryProvider.overrideWithValue(patients),
    sheetPickerProvider.overrideWithValue(picker),
    sheetImageProcessorProvider.overrideWithValue(const InlineSheetImageProcessor()),
  ];

  /// A screen with one button that runs [captureIdentity]; the result lands in the returned list.
  Future<List<IdentityResult?>> pumpCapture(WidgetTester tester, {bool manual = false, Size size = phoneSize}) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    AppColors.use(Brightness.light);
    final results = <IdentityResult?>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [onlineProvider.overrideWith((ref) => Stream.value(true)), ...overrides().cast()],
        child: MaterialApp(
          theme: buildConsentTheme(Brightness.light),
          locale: const Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async => results.add(await captureIdentity(context, manual: manual)),
                  child: const Text('start'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('start'));
    await tester.pumpAndSettle();
    return results;
  }

  bool submitEnabled(WidgetTester tester) => tester.widget<FilledButton>(find.byKey(const Key('patient-submit'))).onPressed != null;

  Future<void> toReview(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('ocr-source-file')));
    await pumpUntil(tester, find.byKey(const Key('ocr-crop')));
    await tester.tap(find.byKey(const Key('ocr-crop-continue')));
    await pumpUntil(tester, find.byKey(const Key('ocr-processing')));
    await pumpUntil(tester, find.byKey(const Key('ocr-box-nationalId')), timeout: const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const Key('patient-submit')));
    await tester.tap(find.byKey(const Key('patient-submit')));
    await tester.pump();
  }

  testWidgets('crop → processing → review: boxes drawn, uncertain and unread fields marked and gating the submit', (tester) async {
    await pumpCapture(tester);
    await tester.tap(find.byKey(const Key('ocr-source-file')));
    await pumpUntil(tester, find.byKey(const Key('ocr-crop')));
    expect(find.byKey(const Key('ocr-crop-handle-topLeft')), findsOneWidget);
    expect(find.byKey(const Key('ocr-enhance')), findsOneWidget);
    await tester.tap(find.byKey(const Key('ocr-crop-continue')));
    await pumpUntil(tester, find.byKey(const Key('ocr-processing')));
    expect(find.textContaining('جارٍ'), findsWidgets);
    await pumpUntil(tester, find.byKey(const Key('ocr-box-nationalId')), timeout: const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 300));

    // The upload is a JPEG within the limits.
    expect(img.JpegDecoder().isValidFile(ocr.submitted.single), isTrue);
    expect(find.byKey(const Key('ocr-box-fullName')), findsOneWidget);
    expect(find.byKey(const Key('ocr-box-fileNo')), findsOneWidget);
    expect(find.text('سلمى فهد العتيبي'), findsOneWidget);
    expect(find.text('1098765431'), findsOneWidget);
    expect(find.byKey(const Key('patient-uncertain-nationalId')), findsOneWidget);
    expect(find.byKey(const Key('patient-uncertain-fileNo')), findsOneWidget);
    expect(find.byKey(const Key('patient-uncertain-fullName')), findsNothing);
    expect(submitEnabled(tester), isFalse);

    await tester.tap(find.byKey(const Key('patient-field-nationalId')));
    await tester.pump();
    expect(submitEnabled(tester), isFalse, reason: 'the unread file number is still untouched');
    await tester.tap(find.byKey(const Key('patient-field-fileNo')));
    await tester.pump();
    expect(submitEnabled(tester), isTrue);
    expect(find.byKey(const Key('ocr-manual')), findsOneWidget);
  });

  testWidgets('create: confirm is called with the patient and only the fields that differ; the result comes back', (tester) async {
    final results = await pumpCapture(tester);
    await toReview(tester);
    await tester.tap(find.byKey(const Key('patient-field-nationalId')));
    await tester.enterText(find.byKey(const Key('patient-field-fileNo')), 'F-30117');
    await tester.pump();
    await submit(tester);
    await tester.pumpAndSettle();

    final created = patients.creates.single.$1;
    expect(created, const NewPatient(fullName: 'سلمى فهد العتيبي', nationalId: '1098765431', fileNo: 'F-30117'));
    final (jobId, patientId, corrected) = ocr.confirms.single;
    expect(jobId, ScriptedOcr.jobId);
    expect(corrected, ['medical_file_no']);
    expect(results.single, IdentityResult(patientId: patientId, ocrJobId: ScriptedOcr.jobId, identitySource: IdentitySource.ocr));
  });

  testWidgets('duplicate step: an existing file number is shown; linking to it confirms with that patient', (tester) async {
    patients.matchAnswer = null; // The fake's duplicate rules: F-20931 belongs to p-002.
    final results = await pumpCapture(tester);
    await toReview(tester);
    await tester.enterText(find.byKey(const Key('patient-field-nationalId')), '1098765439');
    await tester.enterText(find.byKey(const Key('patient-field-fileNo')), 'F-20931');
    await tester.pump();
    await submit(tester);
    await pumpUntil(tester, find.byKey(const Key('patient-outcome-file-no')));
    expect(find.text('التحقق من التكرار'), findsWidgets);
    await tester.ensureVisible(find.byKey(const Key('patient-open-existing')));
    await tester.tap(find.byKey(const Key('patient-open-existing')));
    await tester.pumpAndSettle();

    expect(patients.creates, isEmpty);
    expect(ocr.confirms.single.$2, 'p-002');
    expect(ocr.confirms.single.$3, ['national_id', 'medical_file_no']);
    expect(results.single!.patientId, 'p-002');
    expect(results.single!.identitySource, IdentitySource.ocr);
  });

  testWidgets('a failed confirm can be retried', (tester) async {
    ocr.confirmErrors.add(ApiError.network);
    final results = await pumpCapture(tester);
    await toReview(tester);
    await tester.tap(find.byKey(const Key('patient-field-nationalId')));
    await tester.tap(find.byKey(const Key('patient-field-fileNo')));
    await tester.pump();
    await submit(tester);
    await pumpUntil(tester, find.byKey(const Key('ocr-confirm-failed')));
    expect(results, isEmpty);
    await tester.tap(find.byKey(const Key('ocr-confirm-retry')));
    await tester.pumpAndSettle();
    expect(ocr.confirms, hasLength(2));
    expect(ocr.confirms.last.$3, isEmpty);
    expect(results.single!.ocrJobId, ScriptedOcr.jobId);
  });

  testWidgets('crop screen: turning and dragging a corner change what is uploaded', (tester) async {
    await pumpCapture(tester);
    await tester.tap(find.byKey(const Key('ocr-source-file')));
    await pumpUntil(tester, find.byKey(const Key('ocr-crop')));
    await tester.tap(find.byKey(const Key('ocr-rotate-right')));
    await tester.pump();
    // Drag the bottom-right corner halfway towards the top-left.
    final frame = tester.getRect(find.byKey(const Key('ocr-crop-frame'))).inflate(18);
    await tester.drag(find.byKey(const Key('ocr-crop-handle-bottomRight')), Offset(-frame.width / 2, -frame.height / 2), touchSlopX: 0, touchSlopY: 0);
    await tester.pump();
    await tester.tap(find.byKey(const Key('ocr-enhance')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ocr-crop-continue')));
    await pumpUntil(tester, find.byKey(const Key('ocr-processing')));
    final sent = img.decodeJpg(ocr.submitted.single)!;
    // 300 × 400 turned is 400 × 300; half of each side is left.
    expect(sent.width, closeTo(200, 6));
    expect(sent.height, closeTo(150, 6));
    await tester.pumpAndSettle();
  });

  testWidgets('docgen_unavailable: try again (a new upload) or enter manually', (tester) async {
    ocr.polls
      ..clear()
      ..addAll([ScriptedOcr.failed('docgen_unavailable'), ScriptedOcr.completed()]);
    await pumpCapture(tester);
    await tester.tap(find.byKey(const Key('ocr-source-file')));
    await pumpUntil(tester, find.byKey(const Key('ocr-crop')));
    await tester.tap(find.byKey(const Key('ocr-crop-continue')));
    await pumpUntil(tester, find.byKey(const Key('ocr-failed-serviceUnavailable')));
    expect(find.byKey(const Key('ocr-manual')), findsOneWidget);
    await tester.tap(find.byKey(const Key('ocr-retry')));
    await pumpUntil(tester, find.byKey(const Key('ocr-box-nationalId')), timeout: const Duration(seconds: 5));
    expect(ocr.submitted, hasLength(2));
  });

  testWidgets('unreadable_image: retake photo goes back to the source', (tester) async {
    ocr.polls
      ..clear()
      ..add(ScriptedOcr.failed('unreadable_image'));
    await pumpCapture(tester);
    await tester.tap(find.byKey(const Key('ocr-source-file')));
    await pumpUntil(tester, find.byKey(const Key('ocr-crop')));
    await tester.tap(find.byKey(const Key('ocr-crop-continue')));
    await pumpUntil(tester, find.byKey(const Key('ocr-failed-unreadableImage')));
    expect(find.byKey(const Key('ocr-retry')), findsNothing);
    await tester.tap(find.byKey(const Key('ocr-retake')));
    await pumpUntil(tester, find.byKey(const Key('ocr-source-file')));
  });

  testWidgets('expired: try again', (tester) async {
    ocr.polls
      ..clear()
      ..add(const OcrJob(id: ScriptedOcr.jobId, status: OcrStatus.expired));
    await pumpCapture(tester);
    await tester.tap(find.byKey(const Key('ocr-source-file')));
    await pumpUntil(tester, find.byKey(const Key('ocr-crop')));
    await tester.tap(find.byKey(const Key('ocr-crop-continue')));
    await pumpUntil(tester, find.byKey(const Key('ocr-failed-expired')));
    expect(find.byKey(const Key('ocr-retry')), findsOneWidget);
  });

  testWidgets('a file that is not an image stays on the source step with a message', (tester) async {
    picker.bytes = Uint8List.fromList(List.filled(64, 1));
    await pumpCapture(tester);
    await tester.tap(find.byKey(const Key('ocr-source-file')));
    await pumpUntil(tester, find.byKey(const Key('ocr-pick-error')));
    expect(ocr.submitted, isEmpty);
  });

  testWidgets('manual fallback from the review: empty form, nothing confirmed, identitySource manual', (tester) async {
    final results = await pumpCapture(tester);
    await toReview(tester);
    await tester.ensureVisible(find.byKey(const Key('ocr-manual')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ocr-manual')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ocr-manual-form')), findsOneWidget);
    expect(find.text('سلمى فهد العتيبي'), findsNothing);
    expect(find.byKey(const Key('patient-uncertain-nationalId')), findsNothing);
    await tester.enterText(find.byKey(const Key('patient-field-fullName')), 'ليلى سامي التجريبية');
    await tester.pump();
    await submit(tester);
    await tester.pumpAndSettle();
    expect(ocr.confirms, isEmpty);
    expect(results.single!.identitySource, IdentitySource.manual);
    expect(results.single!.ocrJobId, isNull);
    expect(patients.creates.single.$1.fullName, 'ليلى سامي التجريبية');
    expect(results.single!.patientId, isNotEmpty);
  });

  testWidgets('captureIdentity(manual: true) opens the manual form at once; closing returns null', (tester) async {
    final results = await pumpCapture(tester, manual: true);
    expect(find.byKey(const Key('ocr-manual-form')), findsOneWidget);
    expect(picker.picks, 0);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(results, [null]);
  });

  testWidgets('tablet: the image and the form sit side by side', (tester) async {
    await pumpCapture(tester, size: tabletSize);
    await toReview(tester);
    final image = tester.getRect(find.byKey(const Key('ocr-sheet-image')));
    final form = tester.getRect(find.byKey(const Key('patient-field-fullName')));
    expect(form.top, lessThan(image.bottom));
    expect(image.overlaps(form), isFalse);
  });

  testWidgets('from the patients search: «قراءة ورقة الفحص» runs the flow, then opens the patient', (tester) async {
    final router = await pumpFeature(tester, location: PatientRoutes.search, overrides: overrides().cast());
    await tester.tap(find.byKey(const Key('patient-ocr')));
    await tester.pumpAndSettle();
    await toReview(tester);
    await tester.tap(find.byKey(const Key('patient-field-nationalId')));
    await tester.tap(find.byKey(const Key('patient-field-fileNo')));
    await tester.pump();
    await submit(tester);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, PatientRoutes.patient(ocr.confirms.single.$2));
  });
}
