import 'package:dental_consent/features/consents/data/fake_consent_repository.dart';
import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/library/domain/library_models.dart';
import 'package:dental_consent/features/patients/data/fake_patient_repository.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dental_consent/features/patients/presentation/patient_providers.dart';
import 'package:dental_consent/features/wizard/domain/wizard_state.dart';
import 'package:dental_consent/features/wizard/presentation/wizard_controller.dart';
import 'package:dental_consent/features/wizard/presentation/wizard_routes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';

/// A general consent's own form fields (`@field` in a `kind: general` template, e.g. the permitted uses of a dental
/// photography consent): the wizard's type step, top-level `fields` of the request, a corrected consent, and
/// `header.fields` of the document. Synthetic data.
void main() {
  const uses = TemplateField(
    key: 'uses',
    type: TemplateFieldType.checkboxes,
    labelAr: 'الاستخدامات المسموح بها',
    labelEn: 'Permitted uses',
    isRequired: true,
    options: [
      FieldOption(key: 'record', labelAr: 'الملف الطبي فقط', labelEn: 'Medical record only'),
      FieldOption(key: 'education', labelAr: 'التعليم دون إظهار الهوية', labelEn: 'Education without identification'),
    ],
  );
  const note = TemplateField(key: 'note', type: TemplateFieldType.text, labelAr: 'ملاحظة', labelEn: 'Note');
  const photography = TemplateSummary(
    id: 'tp-PHOTO',
    code: 'GEN-PHOTOGRAPHY',
    kind: 'general',
    titleAr: 'إقرار تصوير الأسنان',
    titleEn: 'Photography',
    fields: [uses, note],
  );
  const plain = TemplateSummary(id: 'tp-PLAIN', code: 'GEN-PLAIN', kind: 'general', titleAr: 'عام', titleEn: 'General');
  const patient = Patient(id: 'p-004', fullName: 'نورة سعد العتيبي', nationalIdLast4: '8123', fileNo: 'F11203');

  group('the API shapes', () {
    test('a general template in the library list carries its fields', () {
      final t = TemplateSummary.fromJson({
        'id': 'tp-1',
        'code': 'GEN-PHOTOGRAPHY',
        'kind': 'general',
        'title_ar': 'إقرار تصوير الأسنان',
        'title_en': 'Photography',
        'fields': [uses.toJson()],
      });
      expect(t.fields, [uses]);
      expect(TemplateSummary.fromJson({'id': 'tp-2', 'kind': 'general'}).fields, isEmpty, reason: 'servers before fields');
    });

    test('Consent reads the general template, the stored answers and the definitions', () {
      final c = Consent.fromJson({
        'id': 'cs-1',
        'number': 'DC-2026-000001',
        'kind': 'general',
        'status': 'signed',
        'patient': {'id': 'p-1', 'full_name': 'مريض'},
        'created_at': '2026-12-26T10:00:00Z',
        'updated_at': '2026-12-26T10:00:00Z',
        'general_template': {'id': 'tp-1', 'code': 'GEN-PHOTOGRAPHY', 'title_ar': 'إقرار تصوير الأسنان', 'title_en': 'Photography'},
        'fields': {
          'uses': {
            'options': ['record'],
            'other': null,
          },
        },
        'template_fields': [uses.toJson()],
      });
      expect(c.generalTemplate?.id, 'tp-1');
      expect(c.generalTemplate?.kind, 'general');
      expect(c.generalTemplate?.fields, [uses]);
      expect(c.templateFields, [uses]);
      expect(c.fields.keys, ['uses']);

      final treatment = Consent.fromJson({
        'id': 'cs-2',
        'number': 'N',
        'kind': 'treatment',
        'status': 'draft',
        'general_template': null,
        'fields': <String, Object?>{},
      });
      expect(treatment.generalTemplate, isNull);
      expect(treatment.fields, isEmpty);
    });

    test('the request sends `fields` with a general consent only, and only when answered', () {
      const answers = {
        'uses': {
          'options': ['record'],
        },
      };
      expect(const NewConsent(patientId: 'p', kind: ConsentKind.general, generalTemplateId: 'tp', fields: answers).toJson()['fields'], answers);
      expect(const NewConsent(patientId: 'p', kind: ConsentKind.general, generalTemplateId: 'tp').toJson(), isNot(contains('fields')));
      expect(const NewConsent(patientId: 'p', fields: answers).toJson(), isNot(contains('fields')));
    });
  });

  group('the wizard state', () {
    (ProviderContainer, NewConsentWizard) make() {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.listen(newConsentWizardProvider, (_, _) {});
      return (c, c.read(newConsentWizardProvider.notifier));
    }

    test('a required general field blocks the type step; the body carries the answered fields at the top level', () {
      final (c, w) = make();
      WizardState s() => c.read(newConsentWizardProvider);
      w
        ..selectPatient(patient)
        ..next()
        ..setKind(ConsentKind.general)
        ..setGeneralTemplate(photography);
      expect(s().issues(WizardStep.type), [WizardIssue.generalRequiredField]);
      expect(s().generalMissingRequired, [uses]);
      expect(w.next(), isFalse);

      w
        ..toggleFieldOption(null, 'uses', 'education')
        ..toggleFieldOption(null, 'uses', 'record')
        ..setFieldText(null, 'note', ' Case 12-B ');
      expect(s().isValid(WizardStep.type), isTrue);
      final body = s().toRequest().toJson();
      expect(body['fields'], {
        'uses': {
          'options': ['record', 'education'],
        },
        'note': 'Case 12-B',
      });
      expect(body['procedures'], isEmpty);
      expect(w.next(), isTrue);
      expect(s().step, WizardStep.questions);
    });

    test('another template starts afresh, the same one keeps its answers; a treatment consent sends no fields', () {
      final (c, w) = make();
      WizardState s() => c.read(newConsentWizardProvider);
      w
        ..selectPatient(patient)
        ..setKind(ConsentKind.general)
        ..setGeneralTemplate(photography)
        ..toggleFieldOption(null, 'uses', 'record')
        ..setGeneralTemplate(photography);
      expect(s().generalAnswers.keys, ['uses']);
      w.setGeneralTemplate(plain);
      expect(s().generalAnswers, isEmpty);
      expect(s().isValid(WizardStep.type), isTrue, reason: 'a template without fields asks nothing');
      expect(s().toRequest().toJson(), isNot(contains('fields')));

      w
        ..setGeneralTemplate(photography)
        ..toggleFieldOption(null, 'uses', 'record')
        ..setKind(ConsentKind.treatment);
      expect(s().issues(WizardStep.type), isEmpty, reason: 'the general fields only count for a general consent');
      expect(s().toRequest().toJson(), isNot(contains('fields')));
    });

    test('a corrected general consent opens with its template and its answers', () {
      final (c, w) = make();
      final consent = Consent(
        summary: ConsentSummary(
          id: 'cs-9',
          number: 'DC-2026-000009',
          kind: ConsentKind.general,
          status: ConsentStatus.signed,
          patientId: patient.id,
          patientName: patient.fullName,
          createdAt: DateTime.utc(2026, 12, 26),
          updatedAt: DateTime.utc(2026, 12, 26),
        ),
        generalTemplate: photography,
        templateFields: const [uses, note],
        fields: const {
          'uses': {
            'options': ['education'],
            'other': null,
          },
          'note': 'Case 12-B',
        },
      );
      w.startCorrection(consent, patient);
      final s = c.read(newConsentWizardProvider);
      expect(s.correctionOf, 'cs-9');
      expect(s.generalTemplate?.id, 'tp-PHOTO');
      expect(s.generalAnswerOf('uses'), const FieldAnswer(options: ['education']));
      expect(s.generalAnswerOf('note'), const FieldAnswer(text: 'Case 12-B'));
      expect(s.isValid(WizardStep.type), isTrue);
    });
  });

  group('the type step', () {
    Future<void> tapVisible(WidgetTester tester, String key) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)));
      await tester.pump();
    }

    testWidgets('the chosen general template asks its fields; a required one blocks «next»; the answers reach the request and the header', (tester) async {
      final patients = FakePatientRepository(latency: Duration.zero);
      final consents = FakeConsentRepository(patient: patients.get, nationalIdOf: patients.nationalIdOf, scope: testConsentScope, latencyMs: 0, seed: false);
      await pumpFeature(
        tester,
        location: WizardRoutes.forPatient('p-004'),
        consents: consents,
        overrides: [patientRepositoryProvider.overrideWithValue(patients)],
      );
      await pumpUntil(tester, find.byKey(const Key('wizard-type-general')));
      await tapVisible(tester, 'wizard-type-general');
      await pumpUntil(tester, find.byKey(const Key('wizard-general-tp-DEMO-GEN-PHOTOGRAPHY')));
      expect(find.byKey(const Key('wizard-fields-general')), findsNothing, reason: 'no template chosen yet');
      await tapVisible(tester, 'wizard-general-tp-DEMO-GEN-PHOTOGRAPHY');

      const base = 'wizard-field-general-uses';
      expect(find.byKey(const Key('wizard-fields-general')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('wizard-fields-general')), matching: find.byType(FilterChip)), findsNWidgets(5));
      expect(find.text('مطلوب'), findsOneWidget);
      expect(find.byKey(const Key('$base-missing')), findsNothing, reason: 'not before the doctor tried');

      await tester.tap(find.byKey(const Key('wizard-next')));
      await tester.pump();
      expect(find.text('أكمل الحقول المطلوبة في بيانات نموذج الإقرار.'), findsOneWidget);
      expect(find.byKey(const Key('$base-missing')), findsOneWidget);
      expect(find.byKey(const Key('wizard-q-la')), findsNothing);

      await tapVisible(tester, '$base-record');
      await tapVisible(tester, '$base-education');
      expect(tester.widget<FilterChip>(find.byKey(const Key('$base-record'))).selected, isTrue);
      expect(find.byKey(const Key('$base-missing')), findsNothing);

      await tester.tap(find.byKey(const Key('wizard-next')));
      await pumpUntil(tester, find.byKey(const Key('wizard-q-la')));
      await tester.tap(find.byKey(const Key('wizard-next')));
      await pumpUntil(tester, find.byKey(const Key('wizard-layout-sequential')));
      await tester.tap(find.byKey(const Key('wizard-next')));
      await pumpUntil(tester, find.byKey(const Key('wizard-review')));
      await tester.tap(find.byKey(const Key('wizard-create')));
      await pumpUntil(tester, find.byKey(const Key('consent-header')));

      expect(consents.created.single.fields, {
        'uses': {
          'options': ['record', 'education'],
        },
      });
      expect(find.byKey(const Key('consent-header-general-fields')), findsOneWidget);
      expect(find.byKey(const Key('consent-field-uses')), findsOneWidget);
      expect(find.byKey(const Key('consent-header-procedure-0')), findsNothing);
    });
  });
}
