import 'package:dental_consent/features/consents/data/fake_consent_repository.dart';
import 'package:dental_consent/features/consents/data/http_consent_repository.dart';
import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/consents/presentation/records_page.dart';
import 'package:dental_consent/features/patients/data/fake_patient_repository.dart';
import 'package:dental_consent/features/patients/data/http_patient_repository.dart';
import 'package:dental_consent/features/patients/presentation/patient_providers.dart';
import 'package:dental_consent/features/patients/presentation/patient_routes.dart';
import 'package:dio/dio.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_adapter.dart';
import 'support/feature_harness.dart';
import 'support/scripted_patients.dart';

/// The patient page of phase 5: the patient's consents (`GET /dc/patients/{patient}/consents`, §12.4) and kept
/// examination sheets (`GET /dc/patients/{patient}/exam-sheets`, §9.4) with the viewer; the patient search's exact age
/// (`?age=`, §9.2). Synthetic data only.
void main() {
  group('HTTP', () {
    late FakeAdapter adapter;

    ApiClient client(Map<String, Object Function(RequestOptions r)> routes) {
      adapter = FakeAdapter(routes);
      final api = ApiClient(tokens: MemoryTokenStore(), baseUrl: 'http://api.test');
      api.dio.httpClientAdapter = adapter;
      return api;
    }

    test('a patient\'s consents, exam sheets with their signed links, and the age filter', () async {
      final api = client({
        'GET /dc/patients/p-1/consents': (_) => {
          'data': [
            {
              'id': 'c-2',
              'number': 'DC-2026-000124',
              'kind': 'addendum',
              'status': 'signed',
              'patient': {'id': 'p-1', 'full_name': 'سارة خالد التجريبية'},
              'parent_id': 'c-1',
              'created_at': '2026-12-19T08:30:00Z',
              'signed_at': '2026-12-19T09:00:00Z',
            },
          ],
        },
        'GET /dc/patients/p-1/exam-sheets': (_) => {
          'data': [
            {'id': 'f-1', 'created_at': '2026-12-18T07:00:00Z', 'url': 'https://api.test/api/v1/dc/exam-sheets/f-1/file?signature=x'},
          ],
        },
        'GET /dc/patients/search': (_) => {
          'data': <Object>[],
          'meta': {'next_cursor': null},
        },
      });
      final consents = await HttpConsentRepository(api).patientConsents('p-1');
      expect(adapter.sent.last.uri.path, '/api/v1/dc/patients/p-1/consents');
      expect(consents.single.kind, ConsentKind.addendum);
      expect(consents.single.signedAt, DateTime.utc(2026, 12, 19, 9));

      final patients = HttpPatientRepository(api);
      final sheets = await patients.examSheets('p-1');
      expect(sheets.single.id, 'f-1');
      expect(sheets.single.createdAt, DateTime.utc(2026, 12, 18, 7));
      expect(sheets.single.isFake, isFalse);

      await patients.search('القحطاني', age: 42);
      expect(adapter.sent.last.uri.queryParameters, {'q': 'القحطاني', 'age': '42'});
      await patients.search('القحطاني');
      expect(adapter.sent.last.uri.queryParameters, {'q': 'القحطاني'});
    });
  });

  group('patient page', () {
    final patients = FakePatientRepository(latency: Duration.zero);
    FakeConsentRepository consents() => FakeConsentRepository(patient: patients.get, scope: testConsentScope, latencyMs: 0, history: true);

    testWidgets('the patient\'s consents and kept exam sheets; a sheet opens full screen', (tester) async {
      await pumpFeature(
        tester,
        location: PatientRoutes.patient('p-004'),
        consents: consents(),
        overrides: [patientRepositoryProvider.overrideWithValue(patients)],
      );
      await pumpUntil(tester, find.byKey(const Key('patient-consents-list')));
      expect(find.text('أوراق الفحص المحفوظة'), findsOneWidget);
      expect(find.byKey(const Key('patient-sheets')), findsOneWidget);
      expect(find.byKey(const Key('patient-sheet-es-p-004-0')), findsOneWidget);
      expect(find.byKey(const Key('patient-sheet-es-p-004-1')), findsOneWidget);
      expect(tester.widgetList<ConsentRow>(find.byType(ConsentRow)).map((r) => r.consent.id), ['cs-1', 'cs-16']);
      expect(find.text('حُفظت 14 ديسمبر 2026'), findsOneWidget);

      await tester.tap(find.byKey(const Key('patient-sheet-es-p-004-0')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('exam-sheet-viewer')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('exam-sheet-viewer')), matching: find.byKey(const Key('exam-sheet-sample'))), findsOneWidget);
      await tester.tap(find.byTooltip('إغلاق'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('exam-sheet-viewer')), findsNothing);
    });

    testWidgets('no sheets kept, and no consents yet', (tester) async {
      await pumpFeature(
        tester,
        location: PatientRoutes.patient('p-030'),
        consents: consents(),
        overrides: [patientRepositoryProvider.overrideWithValue(patients)],
      );
      await pumpUntil(tester, find.byKey(const Key('patient-sheets-empty')));
      expect(find.text('لا توجد أوراق فحص محفوظة لهذا المريض.'), findsOneWidget);
      await pumpUntil(tester, find.byKey(const Key('patient-consents')));
    });
  });

  group('patient search by age', () {
    testWidgets('an exact age narrows the search; it is sent with the query and can be removed', (tester) async {
      final repo = ScriptedPatients();
      await pumpFeature(tester, location: PatientRoutes.search, overrides: [patientRepositoryProvider.overrideWithValue(repo)]);
      await pumpUntil(tester, find.byKey(const Key('patient-search')));

      await tester.tap(find.byKey(const Key('patient-age-filter')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('patient-age-field')), '130');
      await tester.tap(find.byKey(const Key('patient-age-apply')));
      await tester.pump();
      expect(find.text('أدخل العمر بالسنوات عددًا صحيحًا من 0 إلى 120.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('patient-age-field')), '٤٢');
      await tester.tap(find.byKey(const Key('patient-age-apply')));
      await tester.pumpAndSettle();
      expect(find.text('العمر: 42'), findsOneWidget);
      expect(find.text('اكتب اسماً أو رقماً للبحث بين المرضى بهذا العمر.'), findsOneWidget, reason: 'the age refines a search');

      await tester.enterText(find.byKey(const Key('patient-search')), 'القحطاني');
      await pumpUntil(tester, find.byKey(const Key('patient-search-results')));
      expect(repo.searches.last, 'القحطاني');
      expect(repo.searchAges.last, 42);
      expect(find.text('محمد عبدالله القحطاني'), findsOneWidget);
      expect(find.text('محمد عبدالرحمن القحطاني'), findsNothing, reason: 'no recorded age');

      await tester.tap(find.descendant(of: find.byKey(const Key('patient-age-chip')), matching: find.byType(Icon)).last);
      await pumpUntil(tester, find.text('محمد عبدالرحمن القحطاني'));
      expect(repo.searchAges.last, isNull);
      expect(find.byKey(const Key('patient-age-filter')), findsOneWidget);
    });
  });
}
