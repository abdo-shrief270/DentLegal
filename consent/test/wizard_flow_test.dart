import 'package:dental_consent/features/consents/data/fake_consent_repository.dart';
import 'package:dental_consent/features/patients/data/fake_patient_repository.dart';
import 'package:dental_consent/features/patients/presentation/patient_providers.dart';
import 'package:dental_consent/features/wizard/domain/identity_capture.dart';
import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/wizard/presentation/identity_capture_provider.dart';
import 'package:dental_consent/features/wizard/presentation/wizard_controller.dart';
import 'package:dental_consent/features/wizard/presentation/wizard_routes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';

/// The wizard on a phone, end to end on the fake data: the examination-sheet reading hands back a patient, the root
/// canal with a tooth number, the pre-ticked questions, the review, then the preview of the new draft.
void main() {
  testWidgets('phone: sheet reading → procedure with tooth → pre-ticked LA and radiography → review → preview', (tester) async {
    final patients = FakePatientRepository(latency: Duration.zero);
    final consents = FakeConsentRepository(patient: patients.get, nationalIdOf: patients.nationalIdOf, scope: testConsentScope, latencyMs: 0, seed: false);
    final capture = _ScriptedCapture(const IdentityResult(patientId: 'p-004', ocrJobId: 'ocr-7', identitySource: IdentitySource.ocr, idDocumentChecked: true));
    await pumpFeature(
      tester,
      location: WizardRoutes.start,
      consents: consents,
      overrides: [patientRepositoryProvider.overrideWithValue(patients), identityCaptureProvider.overrideWithValue(capture)],
    );
    await pumpUntil(tester, find.byKey(const Key('wizard-patient-ocr')));

    // Patient: nothing chosen yet, so «next» shows the issue instead of moving on.
    await tester.tap(find.byKey(const Key('wizard-next')));
    await tester.pump();
    expect(find.byKey(const Key('wizard-issues')), findsOneWidget);

    await tester.tap(find.byKey(const Key('wizard-patient-ocr')));
    await pumpUntil(tester, find.byKey(const Key('wizard-patient-selected')));
    expect(capture.calls, 1);
    expect(find.text('نورة سعد العتيبي'), findsOneWidget);
    // The chosen patient: masked mobile and the recorded age; the identity-document tick carried from the reading.
    expect(find.descendant(of: find.byKey(const Key('wizard-patient-mobile')), matching: find.text('\u206605• ••• 0203\u2069')), findsOneWidget);
    expect(find.text('29 سنة'), findsOneWidget);
    expect(tester.widget<CheckboxListTile>(find.byKey(const Key('wizard-id-document-checked'))).value, isTrue);

    // Type: treatment by default.
    await tester.tap(find.byKey(const Key('wizard-next')));
    await pumpUntil(tester, find.byKey(const Key('wizard-type-treatment')));
    await tester.tap(find.byKey(const Key('wizard-next')));

    // Procedures: the root canal, tooth 36.
    await pumpUntil(tester, find.byKey(const Key('wizard-specialty-sp-endodontics')));
    await tester.ensureVisible(find.byKey(const Key('wizard-specialty-sp-endodontics')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wizard-specialty-sp-endodontics')));
    await pumpUntil(tester, find.byKey(const Key('wizard-procedure-pr-ENDO-RCT')));
    await tester.ensureVisible(find.byKey(const Key('wizard-procedure-pr-ENDO-RCT')));
    await tester.tap(find.byKey(const Key('wizard-procedure-pr-ENDO-RCT')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('wizard-tooth-pr-ENDO-RCT')));
    await tester.enterText(find.descendant(of: find.byKey(const Key('wizard-tooth-pr-ENDO-RCT')), matching: find.byType(EditableText)), '٣٦');
    await tester.pump();
    await tester.tap(find.byKey(const Key('wizard-next')));

    // Questions: LA and radiography pre-ticked from the procedure (checked in the request below).
    await pumpUntil(tester, find.byKey(const Key('wizard-q-la')));
    await tester.tap(find.byKey(const Key('wizard-next')));

    // Layout, then review.
    await pumpUntil(tester, find.byKey(const Key('wizard-layout-sequential')));
    await tester.tap(find.byKey(const Key('wizard-next')));
    await pumpUntil(tester, find.byKey(const Key('wizard-review')));
    expect(find.byKey(const Key('wizard-review-procedure-0')), findsOneWidget);
    // «القسم / الوحدة» on the review: optional, printed in the header.
    await tester.enterText(find.byKey(const Key('wizard-department')), 'قسم علاج الجذور');
    await tester.pump();

    await tester.ensureVisible(find.byKey(const Key('wizard-create')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('wizard-create')));
    await pumpUntil(tester, find.byKey(const Key('consent-header')));
    expect(find.byKey(const Key('consent-watermark')), findsOneWidget);

    // The preview header (§9.5): the national ID in full, the mobile masked, the age.
    final header = find.byKey(const Key('consent-header-patient'));
    expect(find.descendant(of: header, matching: find.textContaining('1045678123')), findsOneWidget);
    expect(find.descendant(of: header, matching: find.textContaining('الجوال \u206605• ••• 0203\u2069')), findsOneWidget);
    expect(find.descendant(of: header, matching: find.textContaining('العمر 29 سنة')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('consent-header-department')), matching: find.text('قسم علاج الجذور')), findsOneWidget);

    final created = consents.created.single;
    expect(created.idDocumentChecked, isTrue);
    expect(created.toJson()['id_document_checked'], isTrue);
    expect(created.patientId, 'p-004');
    expect(created.identitySource, 'ocr');
    expect(created.ocrJobId, 'ocr-7');
    expect(created.localAnaesthesia, isTrue);
    expect(created.radiography, isTrue);
    expect(created.procedures.single.procedureId, 'pr-ENDO-RCT');
    expect(created.procedures.single.placeholders.tooth, '36');
    expect(created.toJson()['department'], 'قسم علاج الجذور');
  });

  testWidgets('tablet: the step list beside the step; the language layout defaults to side by side', (tester) async {
    final patients = FakePatientRepository(latency: Duration.zero);
    await pumpFeature(tester, location: WizardRoutes.forPatient('p-004'), size: tabletSize, overrides: [patientRepositoryProvider.overrideWithValue(patients)]);
    await pumpUntil(tester, find.byKey(const Key('wizard-type-treatment')));
    expect(find.byKey(const Key('wizard-step-list')), findsOneWidget);
    expect(find.byKey(const Key('wizard-rail-patient')), findsOneWidget);
    final element = tester.element(find.byKey(const Key('wizard-step-list')));
    expect(ProviderScope.containerOf(element).read(newConsentWizardProvider).effectiveLayout, LanguageLayout.sideBySide);
  });
}

class _ScriptedCapture implements IdentityCapture {
  _ScriptedCapture(this.result);

  final IdentityResult result;
  int calls = 0;

  @override
  Future<IdentityResult?> capture(BuildContext context) async {
    calls++;
    return result;
  }
}
