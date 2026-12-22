import 'package:dental_consent/features/consents/data/fake_consent_repository.dart';
import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/library/data/fake_library_repository.dart';
import 'package:dental_consent/features/library/domain/library_models.dart';
import 'package:dental_consent/features/library/presentation/library_providers.dart';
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

/// A template's form fields (`@field`): the answers as the wizard holds them, the request body, the header the
/// document freezes, and the procedures step (chips, «Other», text, required fields blocking «next»). Synthetic data.
void main() {
  const history = TemplateField(
    key: 'medical_history',
    type: TemplateFieldType.checkboxes,
    labelAr: 'التاريخ الطبي',
    labelEn: 'Medical History',
    allowsOther: true,
    options: [
      FieldOption(key: 'diabetes', labelAr: 'سكري', labelEn: 'Diabetes'),
      FieldOption(key: 'hypertension', labelAr: 'ضغط', labelEn: 'Hypertension'),
      FieldOption(key: 'smoking', labelAr: 'تدخين', labelEn: 'Smoking'),
    ],
  );
  const kind = TemplateField(
    key: 'procedure_type',
    type: TemplateFieldType.choice,
    labelAr: 'نوع الإجراء',
    labelEn: 'Procedure',
    allowsOther: true,
    isRequired: true,
    options: [
      FieldOption(key: 'simple', labelAr: 'بسيط', labelEn: 'Simple'),
      FieldOption(key: 'surgical', labelAr: 'جراحي', labelEn: 'Surgical'),
    ],
  );
  const system = TemplateField(key: 'implant_system', type: TemplateFieldType.text, labelAr: 'نظام الزرعة', labelEn: 'Implant system');

  group('the API shapes', () {
    test('definitions parse from the library JSON; unknown types are skipped; toJson round-trips', () {
      final json = [
        history.toJson(),
        {'key': 'x', 'type': 'slider', 'label_ar': 'س', 'label_en': 'X'},
        kind.toJson(),
        system.toJson(),
      ];
      final fields = TemplateField.listFromJson(json);
      expect(fields, [history, kind, system]);
      expect(kind.toJson()['required'], isTrue);
      expect(kind.toJson()['other'], isTrue);
      expect((history.toJson()['options'] as List).first, {'key': 'diabetes', 'label_ar': 'سكري', 'label_en': 'Diabetes'});
      final procedure = Procedure.fromJson({'id': 'pr-1', 'specialty_id': 'sp-1', 'code': 'X', 'name_ar': 'إجراء', 'name_en': 'Procedure', 'fields': json});
      expect(procedure.fields, hasLength(3));
    });

    test('an answer is sent in the request shape only when something is ticked or written', () {
      expect(const FieldAnswer().toJson(history), isNull);
      expect(const FieldAnswer(options: ['smoking', 'diabetes']).toJson(history), {
        'options': ['diabetes', 'smoking'],
      }, reason: 'in the template order');
      expect(const FieldAnswer(otherChosen: true, other: '  ').toJson(history), isNull, reason: 'an empty Other is nothing');
      expect(const FieldAnswer(options: ['diabetes'], otherChosen: true, other: ' ربو ').toJson(history), {
        'options': ['diabetes'],
        'other': 'ربو',
      });
      expect(const FieldAnswer(options: ['surgical']).toJson(kind), {'option': 'surgical'});
      expect(const FieldAnswer(options: ['surgical'], otherChosen: true, other: 'زراعة').toJson(kind), {'other': 'زراعة'});
      expect(const FieldAnswer(text: ' Nobel ').toJson(system), 'Nobel');
      expect(const FieldAnswer(text: '  ').toJson(system), isNull);
    });

    test('stored answers come back into the wizard (a corrected consent)', () {
      expect(
        FieldAnswer.fromJson(history, {
          'options': ['diabetes'],
          'other': 'ربو',
        }),
        const FieldAnswer(options: ['diabetes'], otherChosen: true, other: 'ربو'),
      );
      expect(FieldAnswer.fromJson(history, ['smoking']), const FieldAnswer(options: ['smoking']));
      expect(FieldAnswer.fromJson(kind, {'option': 'simple'}), const FieldAnswer(options: ['simple']));
      expect(FieldAnswer.fromJson(kind, {'other': 'زراعة'}), const FieldAnswer(otherChosen: true, other: 'زراعة'));
      expect(FieldAnswer.fromJson(system, 'Nobel'), const FieldAnswer(text: 'Nobel'));
      expect(FieldAnswer.fromJson(system, 42), const FieldAnswer());
    });

    test('the header lists every option with its box, the Other text and the text value', () {
      final h = HeaderField.resolve(history, {
        'options': ['hypertension'],
        'other': 'ربو',
      });
      expect([for (final o in h.options) (o.key, o.checked)], [('diabetes', false), ('hypertension', true), ('smoking', false)]);
      expect(h.other, 'ربو');
      expect(h.text, isNull);
      expect(HeaderField.resolve(system, 'Nobel').text, 'Nobel');
      expect(HeaderField.resolve(kind, null).isEmpty, isTrue);

      final json = h.toJson();
      expect(json['type'], 'checkboxes');
      expect((json['options'] as List)[1], {'key': 'hypertension', 'label_ar': 'ضغط', 'label_en': 'Hypertension', 'checked': true});
      expect(HeaderField.fromJson(json), h);
    });
  });

  group('the wizard state', () {
    const patient = Patient(id: 'p-004', fullName: 'نورة سعد العتيبي', nationalIdLast4: '8123', fileNo: 'F11203');
    const procedure = Procedure(
      id: 'pr-X',
      specialtyId: 'sp-1',
      code: 'X',
      nameAr: 'خلع',
      nameEn: 'Extraction',
      templateId: 'tp-X',
      fields: [history, kind, system],
    );

    (ProviderContainer, NewConsentWizard) make() {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.listen(newConsentWizardProvider, (_, _) {});
      return (c, c.read(newConsentWizardProvider.notifier));
    }

    test('a required field blocks the procedures step until answered; the body carries the answered fields only', () {
      final (c, w) = make();
      WizardState s() => c.read(newConsentWizardProvider);
      w
        ..selectPatient(patient)
        ..next()
        ..next()
        ..toggleProcedure(procedure);
      expect(s().issues(WizardStep.procedures), [WizardIssue.requiredField]);
      expect(s().procedures.single.missingRequired, [kind]);
      expect(w.next(), isFalse);

      w
        ..chooseFieldOption('pr-X', 'procedure_type', 'simple')
        ..toggleFieldOption('pr-X', 'medical_history', 'smoking')
        ..toggleFieldOption('pr-X', 'medical_history', 'diabetes')
        ..toggleFieldOption('pr-X', 'medical_history', 'smoking');
      expect(s().isValid(WizardStep.procedures), isTrue);
      expect(s().toRequest().toJson()['procedures'], [
        {
          'procedure_id': 'pr-X',
          'placeholders': {'tooth': null, 'area': null},
          'fields': {
            'medical_history': {
              'options': ['diabetes'],
            },
            'procedure_type': {'option': 'simple'},
          },
        },
      ]);

      // «Other» on a choice replaces the option; with no text it answers nothing, so the field is missing again.
      w.setFieldOtherChosen('pr-X', 'procedure_type', true, single: true);
      expect(s().issues(WizardStep.procedures), [WizardIssue.requiredField]);
      w
        ..setFieldOther('pr-X', 'procedure_type', 'زراعة')
        ..setFieldText('pr-X', 'implant_system', ' Nobel ');
      expect(s().procedures.single.fieldsJson, {
        'medical_history': {
          'options': ['diabetes'],
        },
        'procedure_type': {'other': 'زراعة'},
        'implant_system': 'Nobel',
      });
      expect(w.next(), isTrue);
    });

    test('a procedure without fields sends no fields key', () {
      final (c, w) = make();
      w
        ..selectPatient(patient)
        ..toggleProcedure(procedure.copyWith(fields: const []));
      final body = c.read(newConsentWizardProvider).toRequest().toJson();
      expect((body['procedures'] as List).single, isNot(contains('fields')));
    });
  });

  group('the procedures step', () {
    Future<FakeConsentRepository> openProcedures(WidgetTester tester, {LibraryRepository? library}) async {
      final patients = FakePatientRepository(latency: Duration.zero);
      final consents = FakeConsentRepository(patient: patients.get, nationalIdOf: patients.nationalIdOf, scope: testConsentScope, latencyMs: 0, seed: false);
      await pumpFeature(
        tester,
        location: WizardRoutes.forPatient('p-004'),
        consents: consents,
        overrides: [patientRepositoryProvider.overrideWithValue(patients), if (library != null) libraryRepositoryProvider.overrideWithValue(library)],
      );
      // Opened for a patient: the wizard starts at the type step.
      await pumpUntil(tester, find.byKey(const Key('wizard-type-treatment')));
      await tester.tap(find.byKey(const Key('wizard-next')));
      await pumpUntil(tester, find.byKey(const Key('wizard-specialty-sp-general')));
      await tester.ensureVisible(find.byKey(const Key('wizard-specialty-sp-general')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('wizard-specialty-sp-general')));
      await pumpUntil(tester, find.byKey(const Key('wizard-procedure-pr-GEN-EXTRACTION')));
      await tester.ensureVisible(find.byKey(const Key('wizard-procedure-pr-GEN-EXTRACTION')));
      await tester.tap(find.byKey(const Key('wizard-procedure-pr-GEN-EXTRACTION')));
      await tester.pump();
      return consents;
    }

    Future<void> tapVisible(WidgetTester tester, String key) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)));
      await tester.pump();
    }

    testWidgets('chips for the options, «Other» with its text; the answers reach the request and the preview header', (tester) async {
      final consents = await openProcedures(tester);
      const base = 'wizard-field-pr-GEN-EXTRACTION-procedure_type';
      expect(find.byKey(const Key('wizard-fields-pr-GEN-EXTRACTION')), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const Key('wizard-fields-pr-GEN-EXTRACTION')), matching: find.byType(ChoiceChip)),
        findsNWidgets(4),
        reason: 'three options and Other',
      );
      expect(find.text('خلع جراحي / ضرس عقل مطمور'), findsOneWidget);

      await tapVisible(tester, '$base-surgical_extraction');
      expect(tester.widget<ChoiceChip>(find.byKey(const Key('$base-surgical_extraction'))).selected, isTrue);
      await tapVisible(tester, '$base-other');
      expect(tester.widget<ChoiceChip>(find.byKey(const Key('$base-surgical_extraction'))).selected, isFalse, reason: 'one choice');
      await tester.enterText(find.descendant(of: find.byKey(const Key('$base-other-text')), matching: find.byType(EditableText)), 'خلع مع تطعيم');
      await tester.pump();

      // On through the remaining steps to the preview.
      await tester.tap(find.byKey(const Key('wizard-next')));
      await pumpUntil(tester, find.byKey(const Key('wizard-q-la')));
      await tester.tap(find.byKey(const Key('wizard-next')));
      await pumpUntil(tester, find.byKey(const Key('wizard-layout-sequential')));
      await tester.tap(find.byKey(const Key('wizard-next')));
      await pumpUntil(tester, find.byKey(const Key('wizard-review')));
      await tester.tap(find.byKey(const Key('wizard-create')));
      await pumpUntil(tester, find.byKey(const Key('consent-header')));

      expect(consents.created.single.procedures.single.fields, {
        'procedure_type': {'other': 'خلع مع تطعيم'},
      });
      expect(find.byKey(const Key('consent-header-fields-0')), findsOneWidget);
      expect(find.byKey(const Key('consent-field-procedure_type-simple_extraction')), findsOneWidget);
      expect(find.text('أخرى (خلع مع تطعيم)'), findsOneWidget);
    });

    testWidgets('a required field left empty blocks «next» and is marked; answering it opens the next step', (tester) async {
      await openProcedures(tester, library: const _RequiredLibrary());
      const base = 'wizard-field-pr-GEN-EXTRACTION-procedure_type';
      expect(find.text('مطلوب'), findsOneWidget);
      expect(find.byKey(const Key('$base-missing')), findsNothing, reason: 'not before the doctor tried');

      await tester.tap(find.byKey(const Key('wizard-next')));
      await tester.pump();
      expect(find.byKey(const Key('wizard-issues')), findsOneWidget);
      expect(find.text('أكمل الحقول المطلوبة في بيانات نموذج الإجراء.'), findsOneWidget);
      expect(find.byKey(const Key('$base-missing')), findsOneWidget);
      expect(find.byKey(const Key('wizard-q-la')), findsNothing);

      await tapVisible(tester, '$base-simple_extraction');
      expect(find.byKey(const Key('$base-missing')), findsNothing);
      await tester.tap(find.byKey(const Key('wizard-next')));
      await pumpUntil(tester, find.byKey(const Key('wizard-q-la')));
    });
  });
}

/// The fake library with the extraction's procedure-type field made required.
class _RequiredLibrary extends FakeLibraryRepository {
  const _RequiredLibrary() : super(latencyMs: 0);

  @override
  Future<List<Procedure>> procedures(String specialtyId) async => [
    for (final p in await super.procedures(specialtyId)) p.copyWith(fields: [for (final f in p.fields) f.copyWith(isRequired: true)]),
  ];
}
