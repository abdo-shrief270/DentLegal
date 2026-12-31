import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dental_consent/features/patients/presentation/patient_providers.dart';
import 'package:dental_consent/features/patients/presentation/patient_routes.dart';
import 'package:dental_consent/features/patients/presentation/widgets/patient_identity_form.dart';
import 'package:dental_consent/l10n/app_localizations.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';
import 'support/scripted_patients.dart';

/// The revised brief's patient rules (docs/dental-consent-api.md §9.2): the national ID and the mobile are required,
/// the mobile is a Saudi number shown in one form, the guardian switch for a minor or a patient without a phone, the
/// optional age (never calculated), «تم التحقق من وثيقة الهوية», and the server's new field codes.
void main() {
  Finder field(PatientField f) => find.byKey(Key('patient-field-${f.name}'));

  Future<List<NewPatient>> pumpForm(WidgetTester tester, {NewPatient initial = const NewPatient(fullName: '')}) async {
    final submitted = <NewPatient>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PatientIdentityForm(initial: initial, onSubmit: submitted.add),
          ),
        ),
      ),
    );
    return submitted;
  }

  Future<void> enter(WidgetTester tester, PatientField f, String text) async {
    await tester.ensureVisible(field(f));
    await tester.enterText(field(f), text);
    await tester.pump();
  }

  Future<void> submit(WidgetTester tester) async {
    // The form is taller than a phone: let any scroll a text field started finish, then bring the button up.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(find.byKey(const Key('patient-submit')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('patient-submit')));
    await tester.pump();
  }

  Finder inField(PatientField f, String text) => find.descendant(of: field(f), matching: find.text(text));

  testWidgets('required: name, national ID and mobile; the mobile must be Saudi; age and file number may stay empty', (tester) async {
    final submitted = await pumpForm(tester);
    await submit(tester);
    expect(find.text('اكتب اسم المريض الكامل.'), findsOneWidget);
    expect(find.text('رقم الهوية مطلوب.'), findsOneWidget);
    expect(find.text('رقم الجوال مطلوب.'), findsOneWidget);
    expect(find.text('أدخل العمر بالسنوات عددًا صحيحًا من 0 إلى 120.'), findsNothing);
    expect(submitted, isEmpty);

    await enter(tester, PatientField.fullName, 'ليان مازن الحربي');
    await enter(tester, PatientField.nationalId, '2044556677');
    await enter(tester, PatientField.mobile, '0400000123');
    await submit(tester);
    expect(find.text('أدخل رقم جوال سعوديًا يبدأ بـ 05، مثل 0500000123.'), findsOneWidget);
    expect(submitted, isEmpty);

    await enter(tester, PatientField.mobile, '٠٥٠٠٠٠٠١٢٣');
    await submit(tester);
    expect(submitted.single, const NewPatient(fullName: 'ليان مازن الحربي', nationalId: '2044556677', mobile: '+966500000123'));
    expect(submitted.single.age, isNull, reason: 'no age typed: none sent, nothing calculated');
    expect(submitted.single.mobileOwner, MobileOwner.patient);
    expect(submitted.single.idDocumentChecked, isFalse);
  });

  testWidgets('the mobile is shown in one form once the field is left', (tester) async {
    await pumpForm(tester);
    await enter(tester, PatientField.mobile, '+966500000123');
    await tester.tap(field(PatientField.fileNo));
    await tester.pump();
    expect(inField(PatientField.mobile, '050 000 0123'), findsOneWidget);
  });

  testWidgets('age is optional: whole years 0–120, with the never-calculated helper', (tester) async {
    final submitted = await pumpForm(
      tester,
      initial: const NewPatient(fullName: 'سلمى فهد العتيبي', nationalId: '1098765431', mobile: '0500000123'),
    );
    expect(find.textContaining('لا يُحسب العمر من تاريخ الميلاد'), findsOneWidget);

    await enter(tester, PatientField.age, '121');
    await submit(tester);
    expect(find.text('أدخل العمر بالسنوات عددًا صحيحًا من 0 إلى 120.'), findsOneWidget);
    expect(submitted, isEmpty);

    await enter(tester, PatientField.age, '٣٤');
    expect(inField(PatientField.age, '34'), findsOneWidget, reason: 'Arabic-Indic digits typed as Latin');
    await submit(tester);
    expect(submitted.single.age, 34);
    expect(find.byKey(const Key('patient-mobile-guardian')), findsNothing, reason: 'an adult with a phone: no guardian switch');
  });

  testWidgets('a minor: the guardian switch appears, on by default; it can be turned off', (tester) async {
    final submitted = await pumpForm(
      tester,
      initial: const NewPatient(fullName: 'ريم التجريبية', nationalId: '1098765431', mobile: '0500000123'),
    );
    expect(find.byKey(const Key('patient-mobile-guardian')), findsNothing);
    await enter(tester, PatientField.age, '9');
    expect(find.byKey(const Key('patient-mobile-guardian')), findsOneWidget);
    expect(tester.widget<SwitchListTile>(find.byKey(const Key('patient-mobile-guardian'))).value, isTrue);
    expect(find.text('هذا الرقم لوليّ الأمر'), findsOneWidget);
    expect(find.text('جوال وليّ الأمر *'), findsOneWidget, reason: 'the field says whose number it is');

    await submit(tester);
    expect(submitted.last.mobileOwner, MobileOwner.guardian);
    expect(submitted.last.age, 9);

    await tester.ensureVisible(find.byKey(const Key('patient-mobile-guardian')));
    await tester.tap(find.byKey(const Key('patient-mobile-guardian')));
    await tester.pump();
    expect(find.text('رقم الجوال *'), findsOneWidget);
    await submit(tester);
    expect(submitted.last.mobileOwner, MobileOwner.patient);
  });

  testWidgets('an adult without a phone: «ليس لدى المريض جوال» brings the guardian switch, on', (tester) async {
    final submitted = await pumpForm(
      tester,
      initial: const NewPatient(fullName: 'سعد التجريبي', nationalId: '1098765431', mobile: '0500000124', age: 70),
    );
    expect(find.byKey(const Key('patient-mobile-guardian')), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('patient-no-phone')));
    await tester.tap(find.byKey(const Key('patient-no-phone')));
    await tester.pump();
    expect(tester.widget<SwitchListTile>(find.byKey(const Key('patient-mobile-guardian'))).value, isTrue);
    await submit(tester);
    expect(submitted.single.mobileOwner, MobileOwner.guardian);
    expect(submitted.single.mobile, '+966500000124');
  });

  testWidgets('«تم التحقق من وثيقة الهوية» is sent as id_document_checked', (tester) async {
    final submitted = await pumpForm(
      tester,
      initial: const NewPatient(fullName: 'سلمى فهد العتيبي', nationalId: '1098765431', mobile: '0500000123'),
    );
    expect(find.text('تم التحقق من وثيقة الهوية'), findsOneWidget);
    expect(find.textContaining('ليس تحققًا حكوميًا'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('patient-id-document-checked')));
    await tester.tap(find.byKey(const Key('patient-id-document-checked')));
    await tester.pump();
    await submit(tester);
    expect(submitted.single.idDocumentChecked, isTrue);
  });

  testWidgets('the server\'s new field codes are shown on their fields, from the codes, until edited', (tester) async {
    final repo = ScriptedPatients()
      ..matchAnswer = const PatientMatch()
      ..createAnswers.add(
        const ApiError(
          'validation_failed',
          'تحقق من البيانات المدخلة.',
          status: 422,
          details: {
            'codes': {
              'mobile': ['invalid_format'],
              'age': ['between'],
              'national_id': ['required'],
              'unknown_field': ['whatever'],
            },
          },
        ),
      );
    await pumpFeature(tester, location: PatientRoutes.add, overrides: [patientRepositoryProvider.overrideWithValue(repo)]);
    await pumpUntil(tester, find.byKey(const Key('patient-submit')));
    await enter(tester, PatientField.fullName, 'وعد فارس الكثيري');
    await enter(tester, PatientField.nationalId, '1199887766');
    await enter(tester, PatientField.mobile, '0500000123');
    await enter(tester, PatientField.age, '30');
    await submit(tester);
    // The banner sits above the form, which is scrolled down to its button on a phone.
    await pumpUntil(tester, find.byKey(const Key('patient-add-error'), skipOffstage: false));
    await tester.ensureVisible(find.byKey(const Key('patient-add-error'), skipOffstage: false));
    await tester.pump();

    expect(find.text('تحقق من الحقول المعلّمة.'), findsOneWidget);
    expect(find.text('أدخل رقم جوال سعوديًا يبدأ بـ 05، مثل 0500000123.'), findsOneWidget);
    expect(find.text('أدخل العمر بالسنوات عددًا صحيحًا من 0 إلى 120.'), findsOneWidget);
    expect(find.text('رقم الهوية مطلوب.'), findsOneWidget);

    await enter(tester, PatientField.mobile, '0500000124');
    expect(find.text('أدخل رقم جوال سعوديًا يبدأ بـ 05، مثل 0500000123.'), findsNothing, reason: 'edited: the server message goes');
    expect(find.text('أدخل العمر بالسنوات عددًا صحيحًا من 0 إلى 120.'), findsOneWidget);
  });

  testWidgets('«الجنس»: optional; a tile chooses male or female, tapping it again clears it; kept from the initial values', (tester) async {
    final submitted = await pumpForm(tester);
    await enter(tester, PatientField.fullName, 'ليان مازن الحربي');
    await enter(tester, PatientField.nationalId, '2044556677');
    await enter(tester, PatientField.mobile, '0500000123');
    expect(find.text('الجنس'), findsOneWidget);

    Future<void> tapSex(PatientSex sex) async {
      await tester.ensureVisible(find.byKey(Key('patient-sex-${sex.name}')));
      await tester.pump();
      await tester.tap(find.byKey(Key('patient-sex-${sex.name}')));
      await tester.pump();
    }

    // The chosen tile carries a check mark.
    bool selected(PatientSex sex) =>
        find.descendant(of: find.byKey(Key('patient-sex-${sex.name}')), matching: find.byIcon(LucideIcons.circleCheck)).evaluate().isNotEmpty;

    // Not chosen: never required.
    await submit(tester);
    expect(submitted.single.sex, isNull);

    await tapSex(PatientSex.female);
    expect(selected(PatientSex.female), isTrue);
    expect(selected(PatientSex.male), isFalse);
    await submit(tester);
    expect(submitted.last.sex, PatientSex.female);

    await tapSex(PatientSex.male);
    await submit(tester);
    expect(submitted.last.sex, PatientSex.male);

    await tapSex(PatientSex.male);
    await submit(tester);
    expect(submitted.last.sex, isNull, reason: 'tapping the chosen tile again clears it');
  });

  testWidgets('«الجنس» from the initial values is kept', (tester) async {
    final submitted = await pumpForm(
      tester,
      initial: const NewPatient(fullName: 'ليان مازن الحربي', nationalId: '2044556677', mobile: '+966500000123', sex: PatientSex.female),
    );
    await submit(tester);
    expect(submitted.single.sex, PatientSex.female);
  });
}
