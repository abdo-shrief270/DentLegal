import 'package:dental_consent/features/patients/data/fake_patient_repository.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dental_consent/features/patients/presentation/patient_providers.dart';
import 'package:dental_consent/features/patients/presentation/patient_routes.dart';
import 'package:dental_consent/features/patients/presentation/patient_search_page.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';
import 'support/scripted_patients.dart';

/// The patient search: detected input type, debounce, and the idle, too-short, loading, results, empty, error and
/// offline states.
void main() {
  late ScriptedPatients repo;
  setUp(() => repo = ScriptedPatients());

  Future<void> open(WidgetTester tester, {bool online = true, Locale locale = const Locale('ar')}) async {
    await pumpFeature(tester, location: PatientRoutes.search, overrides: [patientRepositoryProvider.overrideWithValue(repo)], online: online, locale: locale);
    await pumpUntil(tester, find.byKey(const Key('patient-search')));
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(const Key('patient-search')), text);
    await tester.pump();
  }

  testWidgets('idle, then too short, then a debounced name search with result cards', (tester) async {
    await open(tester);
    expect(find.byKey(const Key('patient-search-idle')), findsOneWidget);

    await type(tester, 'مح');
    expect(find.byKey(const Key('patient-search-too-short')), findsOneWidget);
    expect(find.byKey(const Key('patient-detected-tooShort')), findsOneWidget);

    repo.searchDelay = const Duration(milliseconds: 500);
    await type(tester, 'القحطاني');
    expect(find.text('بحث بالاسم'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    expect(repo.searches, isEmpty, reason: 'still within the debounce');
    await tester.pump(PatientSearchPage.debounce);
    expect(repo.searches, ['القحطاني']);
    expect(find.byKey(const Key('patient-search-loading')), findsOneWidget);

    await pumpUntil(tester, find.byKey(const Key('patient-search-results')));
    expect(find.text('3 نتائج'), findsOneWidget);
    expect(find.text('محمد عبدالله القحطاني'), findsOneWidget);
    expect(find.text('\u2066•••• 5678\u2069'), findsOneWidget);
    expect(find.text('\u2066F10442\u2069'), findsOneWidget);
    expect(find.text('3 إقرارات'), findsOneWidget);
  });

  testWidgets('national ID (Arabic-Indic digits) and file number are detected and sent normalised', (tester) async {
    await open(tester);
    await type(tester, '١٠١٢٣٤٥٦٧٨');
    expect(find.text('بحث برقم الهوية'), findsOneWidget);
    await pumpUntil(tester, find.byKey(const Key('patient-search-results')));
    expect(repo.searches.last, '1012345678');
    expect(find.text('محمد عبدالله القحطاني'), findsOneWidget);

    await type(tester, 'f-20931');
    expect(find.text('بحث برقم الملف'), findsOneWidget);
    await pumpUntil(tester, find.text('محمد عبدالله الشهري'));
    expect(repo.searches.last, 'F-20931');
  });

  testWidgets('a mobile number (any Saudi form, Arabic-Indic digits) is searched by mobile, sent as 05…; a shared number finds both', (tester) async {
    await open(tester);
    await type(tester, '+966 50 000 0201');
    expect(find.byKey(const Key('patient-detected-mobile')), findsOneWidget);
    expect(find.text('بحث برقم الجوال'), findsOneWidget);
    await pumpUntil(tester, find.byKey(const Key('patient-search-results')));
    expect(repo.searches.last, FakePatientRepository.demoSharedMobile);
    expect(find.text('محمد عبدالله الشهري'), findsOneWidget);
    expect(find.text('محمد عبدالرحمن القحطاني'), findsOneWidget);
    expect(find.text('\u206605• ••• 0201\u2069'), findsNWidgets(2), reason: 'cards show the mobile masked');

    await type(tester, '٠٥٠٠٠٠٠٩٩٩');
    expect(find.byKey(const Key('patient-detected-mobile')), findsOneWidget, reason: 'a 10-digit 05… is a mobile, not a national ID');
    await pumpUntil(tester, find.byKey(const Key('patient-search-empty')));
    expect(repo.searches.last, '0500000999');
    await tester.tap(find.descendant(of: find.byKey(const Key('patient-search-empty')), matching: find.text('مريض جديد')));
    await pumpUntil(tester, find.byKey(const Key('patient-field-mobile')));
    expect(find.descendant(of: find.byKey(const Key('patient-field-mobile')), matching: find.text('050 000 0999')), findsOneWidget);
  });

  testWidgets('no match: the empty state offers to add the patient, pre-filled', (tester) async {
    await open(tester);
    await type(tester, 'F-99999');
    await pumpUntil(tester, find.byKey(const Key('patient-search-empty')));
    expect(find.text('لا يوجد مريض مطابق'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byKey(const Key('patient-search-empty')), matching: find.text('مريض جديد')));
    await pumpUntil(tester, find.byKey(const Key('patient-field-fileNo')));
    expect(find.descendant(of: find.byKey(const Key('patient-field-fileNo')), matching: find.text('F-99999')), findsOneWidget);
  });

  testWidgets('a server error offers retry', (tester) async {
    repo.searchAnswer = const ApiError('server_error', 'x', status: 500);
    await open(tester);
    await type(tester, 'نورة');
    await pumpUntil(tester, find.byKey(const Key('patient-search-error')));
    repo.searchAnswer = null;
    await tester.tap(find.text('إعادة المحاولة'));
    await pumpUntil(tester, find.text('نورة سعد العتيبي'));
  });

  testWidgets('a network failure shows the offline state', (tester) async {
    repo.searchAnswer = ApiError.network;
    await open(tester);
    await type(tester, 'نورة');
    await pumpUntil(tester, find.byKey(const Key('patient-search-offline')));
  });

  testWidgets('offline: no request is sent and the offline state is shown', (tester) async {
    await open(tester, online: false, locale: const Locale('en'));
    await type(tester, 'Sarah');
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('patient-search-offline')), findsOneWidget);
    expect(find.text("You're offline"), findsOneWidget);
    expect(repo.searches, isEmpty);
  });

  testWidgets('a result opens the patient page, with the consents placeholder', (tester) async {
    repo.searchAnswer = [const Patient(id: 'p-007', fullName: 'فيصل ناصر الحربي', nationalIdLast4: '3456')];
    await open(tester);
    await type(tester, 'فيصل');
    await pumpUntil(tester, find.byKey(const Key('patient-card-p-007')));
    await tester.tap(find.byKey(const Key('patient-card-p-007')));
    await pumpUntil(tester, find.byKey(const Key('patient-name')));
    await pumpUntil(tester, find.text('لا توجد إقرارات بعد'));
    expect(find.byKey(const Key('patient-new-consent')), findsOneWidget);
    expect(find.text('غير مسجّل'), findsNWidgets(2), reason: 'p-007 has no file number and no recorded age');
    // The patient page shows the mobile masked, never in full (§9.2).
    expect(find.descendant(of: find.byKey(const Key('patient-mobile')), matching: find.textContaining('05• ••• 0206')), findsOneWidget);
    expect(find.textContaining('0500000206'), findsNothing);
  });
}
