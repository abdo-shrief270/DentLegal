import 'package:dental_consent/features/patients/data/fake_patient_repository.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dental_consent/features/patients/presentation/patient_providers.dart';
import 'package:dental_consent/features/patients/presentation/patient_routes.dart';
import 'package:dental_consent/features/patients/presentation/widgets/patient_identity_form.dart';
import 'package:dental_consent/l10n/app_localizations.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';
import 'support/scripted_patients.dart';

/// Adding a patient: validation, the three duplicate outcomes of plan §7, the 409s, and the uncertain-field gate the
/// examination-sheet reading will use.
void main() {
  late ScriptedPatients repo;
  setUp(() => repo = ScriptedPatients());

  Future<GoRouter> open(WidgetTester tester, {String location = PatientRoutes.add}) =>
      pumpFeature(tester, location: location, overrides: [patientRepositoryProvider.overrideWithValue(repo)]);

  /// A new, unused national ID and a synthetic mobile unless a test gives its own.
  Future<void> fill(
    WidgetTester tester, {
    String name = '',
    String nationalId = '1199000001',
    String mobile = '0500000123',
    String age = '',
    String fileNo = '',
  }) async {
    await pumpUntil(tester, find.byKey(const Key('patient-submit')));
    await tester.enterText(find.byKey(const Key('patient-field-fullName')), name);
    await tester.enterText(find.byKey(const Key('patient-field-nationalId')), nationalId);
    await tester.enterText(find.byKey(const Key('patient-field-age')), age);
    await tester.enterText(find.byKey(const Key('patient-field-mobile')), mobile);
    await tester.enterText(find.byKey(const Key('patient-field-fileNo')), fileNo);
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

  String location(GoRouter r) => r.state.uri.path;

  testWidgets('validation: name required; national ID 10 digits starting with 1 or 2; Arabic-Indic digits converted', (tester) async {
    await open(tester);
    await fill(tester, name: '', nationalId: '3012345678');
    await submit(tester);
    expect(find.text('اكتب اسم المريض الكامل.'), findsOneWidget);
    expect(find.text('يتكوّن رقم الهوية من 10 أرقام، ويبدأ بالرقم 1 أو 2.'), findsOneWidget);
    expect(repo.creates, isEmpty);

    await tester.enterText(find.byKey(const Key('patient-field-nationalId')), '٢٠٤٤٥٥٦٦٧٧');
    await tester.pump();
    expect(find.text('2044556677'), findsOneWidget, reason: 'typed in Arabic-Indic digits, shown and sent in Latin');
    await tester.enterText(find.byKey(const Key('patient-field-fullName')), 'ليان مازن الحربي');
    await submit(tester);
    await pumpUntil(tester, find.byKey(const Key('patient-name')));
    expect(repo.creates.single.$1, const NewPatient(fullName: 'ليان مازن الحربي', nationalId: '2044556677', mobile: '+966500000123'));
  });

  testWidgets('national ID match: the existing patient, only «open this patient»', (tester) async {
    final router = await open(tester);
    await fill(tester, name: 'محمد القحطاني', nationalId: FakePatientRepository.demoNationalId);
    await submit(tester);
    await pumpUntil(tester, find.byKey(const Key('patient-outcome-national-id')));

    expect(find.text('هذا المريض مسجّل مسبقًا'), findsOneWidget);
    expect(find.text('محمد عبدالله القحطاني'), findsOneWidget);
    expect(find.byKey(const Key('patient-continue-new')), findsNothing);
    expect(find.byKey(const Key('patient-create-new')), findsNothing);
    expect(repo.creates, isEmpty);

    await tester.tap(find.byKey(const Key('patient-open-existing')));
    await pumpUntil(tester, find.byKey(const Key('patient-name')));
    expect(location(router), '/home/patients/p-001');
  });

  testWidgets('file-number match: a warning; «continue as new» sends confirm_file_no_duplicate', (tester) async {
    final router = await open(tester);
    await fill(tester, name: 'خالد سالم البلوي', fileNo: FakePatientRepository.demoFileNo);
    await submit(tester);
    await pumpUntil(tester, find.byKey(const Key('patient-outcome-file-no')));

    expect(find.text('رقم الملف مستخدم'), findsOneWidget);
    expect(find.text('محمد عبدالله الشهري'), findsOneWidget);
    expect(find.byKey(const Key('patient-open-existing')), findsOneWidget);

    // Back to the form keeps what was typed.
    await tester.tap(find.byKey(const Key('patient-edit-details')));
    await tester.pump();
    expect(find.text('خالد سالم البلوي'), findsOneWidget);
    await submit(tester);
    await pumpUntil(tester, find.byKey(const Key('patient-continue-new')));

    await tester.tap(find.byKey(const Key('patient-continue-new')));
    await pumpUntil(tester, find.byKey(const Key('patient-name')));
    expect(repo.creates.single.$2, isTrue);
    expect(location(router), startsWith('/home/patients/p-9'));
  });

  testWidgets('similar names only: possible matches, never linked; creating a new patient is the user\'s choice', (tester) async {
    final router = await open(tester);
    await fill(tester, name: 'محمد عبدالله');
    await submit(tester);
    await pumpUntil(tester, find.byKey(const Key('patient-outcome-names')));

    expect(find.text('مرضى بأسماء مشابهة'), findsOneWidget);
    expect(find.text('محمد عبدالله القحطاني'), findsOneWidget);
    expect(find.text('محمد عبدالله الشهري'), findsOneWidget);
    expect(location(router), PatientRoutes.add, reason: 'nothing opened or linked automatically');
    expect(repo.creates, isEmpty);

    await tester.ensureVisible(find.byKey(const Key('patient-create-new')));
    await tester.tap(find.byKey(const Key('patient-create-new')));
    await pumpUntil(tester, find.byKey(const Key('patient-name')));
    expect(repo.creates.single.$2, isFalse);
  });

  testWidgets('same mobile (a shared family number): listed, never linked; creating a new patient is allowed', (tester) async {
    final router = await open(tester);
    await fill(tester, name: 'جود عادل التجريبية', mobile: FakePatientRepository.demoSharedMobile);
    await submit(tester);
    await pumpUntil(tester, find.byKey(const Key('patient-outcome-mobile')));
    expect(find.byKey(const Key('patient-outcome-names')), findsNothing);
    expect(find.text('رقم الجوال مسجّل لمريض آخر'), findsOneWidget);
    expect(find.byKey(const Key('patient-card-p-002')), findsOneWidget);
    expect(find.byKey(const Key('patient-card-p-003')), findsOneWidget);
    expect(location(router), PatientRoutes.add);
    await tester.ensureVisible(find.byKey(const Key('patient-create-new')));
    await tester.tap(find.byKey(const Key('patient-create-new')));
    await pumpUntil(tester, find.byKey(const Key('patient-name')));
    expect(repo.creates.single.$1.mobile, '+966500000201');
  });

  testWidgets('no match: created at once', (tester) async {
    await open(tester);
    await fill(tester, name: 'وعد فارس الكثيري', nationalId: '1199887766', fileNo: 'f-55001');
    await submit(tester);
    await pumpUntil(tester, find.byKey(const Key('patient-name')));
    expect(repo.creates.single.$1, const NewPatient(fullName: 'وعد فارس الكثيري', nationalId: '1199887766', mobile: '+966500000123', fileNo: 'F-55001'));
    expect(tester.widget<Text>(find.byKey(const Key('patient-name'))).data, 'وعد فارس الكثيري');
    await pumpUntil(tester, find.text('لا توجد إقرارات بعد'));
  });

  testWidgets('409 patient_duplicate after a clean check: the national-ID outcome for the patient in details', (tester) async {
    repo
      ..matchAnswer = const PatientMatch()
      ..createAnswers.add(const PatientConflict(PatientConflict.duplicate, 'p-004'));
    await open(tester);
    await fill(tester, name: 'نورة العتيبي', nationalId: '1045678123');
    await submit(tester);
    await pumpUntil(tester, find.byKey(const Key('patient-outcome-national-id')));
    expect(find.text('نورة سعد العتيبي'), findsOneWidget);
    expect(find.byKey(const Key('patient-continue-new')), findsNothing);
  });

  testWidgets('409 patient_file_no_exists: the file-number warning; continuing confirms', (tester) async {
    repo
      ..matchAnswer = const PatientMatch()
      ..createAnswers.add(const PatientConflict(PatientConflict.fileNoExists, 'p-002'));
    await open(tester);
    await fill(tester, name: 'تميم عادل', fileNo: 'F-20931');
    await submit(tester);
    await pumpUntil(tester, find.byKey(const Key('patient-outcome-file-no')));
    await tester.tap(find.byKey(const Key('patient-continue-new')));
    await pumpUntil(tester, find.byKey(const Key('patient-name')));
    expect(repo.creates.map((c) => c.$2), [false, true]);
  });

  testWidgets('a network failure while creating says so and keeps the review', (tester) async {
    repo.createAnswers.add(ApiError.network);
    await open(tester);
    await fill(tester, name: 'محمد عبدالله');
    await submit(tester);
    await pumpUntil(tester, find.byKey(const Key('patient-create-new')));
    await tester.ensureVisible(find.byKey(const Key('patient-create-new')));
    await tester.tap(find.byKey(const Key('patient-create-new')));
    await pumpUntil(tester, find.byKey(const Key('patient-add-error')));
    expect(find.textContaining('تعذّر الاتصال بالخادم'), findsOneWidget);
    expect(find.byKey(const Key('patient-outcome-names')), findsOneWidget);
  });

  group('uncertain fields', () {
    Future<List<NewPatient>> pumpForm(WidgetTester tester, Set<PatientField> uncertain) async {
      final submitted = <NewPatient>[];
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PatientIdentityForm(
                initial: const NewPatient(fullName: 'سلمى فهد العتيبي', nationalId: '١٠٩٨٧٦٥٤٣١', mobile: '0500000123', fileNo: 'F-30117'),
                uncertain: uncertain,
                onSubmit: submitted.add,
              ),
            ),
          ),
        ),
      );
      return submitted;
    }

    bool enabled(WidgetTester tester) => tester.widget<FilledButton>(find.byKey(const Key('patient-submit'))).onPressed != null;

    testWidgets('pre-filled values (digits converted); uncertain fields are highlighted and block submit until touched', (tester) async {
      final submitted = await pumpForm(tester, {PatientField.nationalId, PatientField.fileNo});
      expect(find.text('1098765431'), findsOneWidget);
      expect(find.byKey(const Key('patient-uncertain-nationalId')), findsOneWidget);
      expect(find.byKey(const Key('patient-uncertain-fileNo')), findsOneWidget);
      expect(find.byKey(const Key('patient-uncertain-fullName')), findsNothing);
      expect(find.text('قراءة غير مؤكدة: راجع هذا الحقل.'), findsNWidgets(2));
      expect(find.byKey(const Key('patient-uncertain-pending')), findsOneWidget);
      expect(enabled(tester), isFalse);

      // Touching a certain field changes nothing.
      await tester.tap(find.byKey(const Key('patient-field-fullName')));
      await tester.pump();
      expect(enabled(tester), isFalse);

      // Editing one uncertain field clears its mark only.
      await tester.enterText(find.byKey(const Key('patient-field-nationalId')), '1098765432');
      await tester.pump();
      expect(find.byKey(const Key('patient-uncertain-nationalId')), findsNothing);
      expect(find.byKey(const Key('patient-uncertain-fileNo')), findsOneWidget);
      expect(enabled(tester), isFalse);

      // Focusing the other without changing it counts as touched.
      await tester.tap(find.byKey(const Key('patient-field-fileNo')));
      await tester.pump();
      expect(find.byKey(const Key('patient-uncertain-pending')), findsNothing);
      expect(enabled(tester), isTrue);

      await tester.ensureVisible(find.byKey(const Key('patient-submit')));
      await tester.tap(find.byKey(const Key('patient-submit')));
      await tester.pump();
      expect(submitted.single, const NewPatient(fullName: 'سلمى فهد العتيبي', nationalId: '1098765432', mobile: '+966500000123', fileNo: 'F-30117'));
    });

    testWidgets('without uncertain fields, submit is open from the start', (tester) async {
      await pumpForm(tester, {});
      expect(enabled(tester), isTrue);
      expect(find.byKey(const Key('patient-uncertain-pending')), findsNothing);
    });

    testWidgets('the old fake-data preview shortcut is gone: the add form opens empty (the sheet reading has its own flow)', (tester) async {
      await open(tester, location: '${PatientRoutes.add}?ocr_preview');
      await pumpUntil(tester, find.byKey(const Key('patient-submit')));
      expect(find.byKey(const Key('patient-uncertain-nationalId')), findsNothing);
      expect(find.text('1098765431'), findsNothing);
    });
  });
}
