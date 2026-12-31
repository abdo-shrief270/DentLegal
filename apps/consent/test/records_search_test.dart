import 'package:dental_consent/features/consents/data/fake_consent_repository.dart';
import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/consents/presentation/consent_routes.dart';
import 'package:dental_consent/features/consents/presentation/records_page.dart';
import 'package:dental_consent/features/patients/data/fake_patient_repository.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';

/// The records search of docs/dental-consent-api.md §12.4: the query's parameters, the fake server's filters on its
/// synthetic history, and the page (text search, the filter sheet, chips, sort, paging as the list scrolls, empty
/// states). Synthetic data only.
void main() {
  final patients = FakePatientRepository(latency: Duration.zero);

  // Seeds (see FakeConsentRepository): drafts cs-1 (p-004, root canal), cs-2 (p-001, extraction with GA cs-3), cs-4
  // (p-006, deep cleaning); history cs-5…cs-17 from 3 Nov to 11 Dec 2026, numbered DC-2026-000041… (cs-7 has GA cs-8).
  FakeConsentRepository history({int pageSize = 20}) => FakeConsentRepository(
    patient: patients.get,
    scope: testConsentScope,
    latencyMs: 0,
    pageSize: pageSize,
    history: true,
    patientIdsFor: (q) async => {for (final p in await patients.search(q)) p.id},
  );

  Future<List<String>> ids(FakeConsentRepository repo, ConsentQuery q) async => [for (final c in (await repo.list(q)).items) c.id];

  group('query', () {
    test('every filter as the contract names it; defaults and empty lists are left out', () {
      expect(const ConsentQuery().toParams(), isEmpty);
      final q = ConsentQuery(
        q: ' DC-2026-0001 ',
        statuses: const [ConsentStatus.signed, ConsentStatus.withdrawn],
        kinds: const [ConsentKind.treatment, ConsentKind.ga],
        procedureId: 'pr-1',
        specialtyId: 'sp-1',
        createdFrom: DateTime(2026, 11, 1),
        createdTo: DateTime(2026, 11, 30),
        signedFrom: DateTime(2026, 12, 1),
        signedTo: DateTime(2026, 12, 9),
        hasGa: false,
        ageMin: 18,
        ageMax: 65,
        sort: ConsentSort.signedAt,
      );
      expect(q.toParams(cursor: 'c2'), {
        'q': 'DC-2026-0001',
        'status': 'signed,withdrawn',
        'kind': 'treatment,ga',
        'procedure_id': 'pr-1',
        'specialty_id': 'sp-1',
        'from': '2026-11-01',
        'to': '2026-11-30',
        'signed_from': '2026-12-01',
        'signed_to': '2026-12-09',
        'has_ga': '0',
        'age_min': 18,
        'age_max': 65,
        'sort': 'signed_at',
        'cursor': 'c2',
      });
      expect(q.filterCount, 7);
      expect(const ConsentQuery(q: 'x').filterCount, 0);
      expect(const ConsentQuery(q: 'x').isNarrowed, isTrue);
      expect(const ConsentQuery(hasGa: true).toParams(), {'has_ga': '1'});
    });

    test('kinds of phase 5 and signed_at are read from the list', () {
      final c = ConsentSummary.fromJson({
        'id': 'c',
        'number': 'DC-2026-000009',
        'kind': 'withdrawal',
        'status': 'signed',
        'patient': {'id': 'p', 'full_name': 'م'},
        'signed_at': '2026-12-19T09:30:00Z',
      });
      expect(c.kind, ConsentKind.withdrawal);
      expect(c.signedAt, DateTime.utc(2026, 12, 19, 9, 30));
      expect(ConsentKind.parse('addendum'), ConsentKind.addendum);
    });
  });

  group('fake server', () {
    test('text: a consent number by its start, or a patient by name, mobile or national ID', () async {
      final repo = history();
      expect(await ids(repo, const ConsentQuery(q: 'dc-2026-000043')), ['cs-8', 'cs-7']);
      expect(await ids(repo, const ConsentQuery(q: 'نورة')), ['cs-1', 'cs-16']);
      expect(await ids(repo, const ConsentQuery(q: '0500000207')), ['cs-17', 'cs-6'], reason: 'p-008 by mobile');
      expect(await ids(repo, const ConsentQuery(q: '1045678123')), ['cs-1', 'cs-16'], reason: 'p-004 by national ID');
      expect(await ids(repo, const ConsentQuery(q: 'DC-2027')), isEmpty);
      expect(await ids(repo, const ConsentQuery(q: 'DC-2026-000043')), ['cs-8', 'cs-7'], reason: 'a full number also finds its -GA record');
    });

    test('status, kind, procedure, specialty, GA and age, AND-ed', () async {
      final repo = history();
      expect(await ids(repo, const ConsentQuery(statuses: [ConsentStatus.withdrawn, ConsentStatus.superseded])), ['cs-12', 'cs-9']);
      expect(await ids(repo, const ConsentQuery(kinds: [ConsentKind.ga])), ['cs-3', 'cs-8']);
      expect(await ids(repo, const ConsentQuery(procedureId: 'pr-ENDO-RCT')), ['cs-1', 'cs-17', 'cs-13', 'cs-12', 'cs-9', 'cs-5']);
      expect(await ids(repo, const ConsentQuery(specialtyId: 'sp-periodontics')), ['cs-4', 'cs-15', 'cs-11', 'cs-6']);
      expect(await ids(repo, const ConsentQuery(hasGa: true)), ['cs-2', 'cs-7'], reason: 'records with a GA record under them');
      expect((await ids(repo, const ConsentQuery(hasGa: false))).length, 15);
      expect(await ids(repo, const ConsentQuery(specialtyId: 'sp-general', kinds: [ConsentKind.ga])), [
        'cs-3',
        'cs-8',
      ], reason: 'a GA record takes its treatment\'s specialty');
      expect(await ids(repo, const ConsentQuery(ageMin: 30, ageMax: 45)), ['cs-3', 'cs-2', 'cs-17', 'cs-10', 'cs-6']);
      expect(await ids(repo, const ConsentQuery(ageMax: 16)), ['cs-4', 'cs-13', 'cs-12'], reason: 'p-009 has no recorded age');
      expect(await ids(repo, const ConsentQuery(statuses: [ConsentStatus.signed], procedureId: 'pr-ENDO-RCT', ageMin: 30)), ['cs-17', 'cs-5']);
    });

    test('created and signed dates, inclusive, in the clinic\'s time zone', () async {
      final repo = history();
      final november = await ids(repo, ConsentQuery(createdFrom: DateTime(2026, 11), createdTo: DateTime(2026, 11, 30)));
      expect(november, ['cs-13', 'cs-12', 'cs-11', 'cs-10', 'cs-9', 'cs-8', 'cs-7', 'cs-6', 'cs-5']);
      expect(await ids(repo, ConsentQuery(signedFrom: DateTime(2026, 12), signedTo: DateTime(2026, 12, 19))), ['cs-17', 'cs-15']);
      expect(await ids(repo, ConsentQuery(signedFrom: DateTime(2026, 12, 11))), ['cs-17']);
      expect(await ids(repo, ConsentQuery(createdTo: DateTime(2026, 11, 3))), ['cs-5']);
    });

    test('sorted by signing: only records with a signing time, newest signing first', () async {
      final repo = history();
      final all = await ids(repo, const ConsentQuery(sort: ConsentSort.signedAt));
      expect(all, ['cs-17', 'cs-15', 'cs-13', 'cs-12', 'cs-11', 'cs-9', 'cs-8', 'cs-7', 'cs-6', 'cs-5']);
      expect((await ids(repo, const ConsentQuery())).first, 'cs-4');
    });

    test('ranges that end before they start are refused like the server (422 field codes)', () async {
      final repo = history();
      Future<Object?> codes(ConsentQuery q) async {
        try {
          await repo.list(q);
          return null;
        } on ApiError catch (e) {
          return e.details['codes'];
        }
      }

      expect(await codes(ConsentQuery(createdFrom: DateTime(2026, 12, 2), createdTo: DateTime(2026, 12))), {
        'to': ['after_or_equal'],
      });
      expect(await codes(ConsentQuery(signedFrom: DateTime(2026, 12, 2), signedTo: DateTime(2026, 12))), {
        'signed_to': ['after_or_equal'],
      });
      expect(await codes(const ConsentQuery(ageMin: 40, ageMax: 30)), {
        'age_max': ['gte'],
      });
    });

    test('the patient\'s records (GET /dc/patients/{patient}/consents), newest first', () async {
      final repo = history();
      expect([for (final c in await repo.patientConsents('p-005')) c.id], ['cs-15', 'cs-5']);
      expect(await repo.patientConsents('p-030'), isEmpty);
    });
  });

  group('page', () {
    Finder sheetScroll() => find.descendant(of: find.byKey(const Key('search-sheet')), matching: find.byType(Scrollable)).first;

    Iterable<ConsentSummary> shown(WidgetTester tester) => tester.widgetList<ConsentRow>(find.byType(ConsentRow)).map((r) => r.consent);

    testWidgets('typing searches after a pause; no result offers to clear', (tester) async {
      await pumpFeature(tester, location: ConsentRoutes.records, consents: history());
      await pumpUntil(tester, find.byKey(const Key('records-list')));
      await tester.enterText(find.byKey(const Key('records-search')), '٠٥٠٠٠٠٠٢٠٧');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      expect(shown(tester).map((c) => c.id), ['cs-17', 'cs-6'], reason: 'Arabic-Indic digits are sent as Latin ones');
      // Number, patient, status badge, kind, dates.
      final row = find.byKey(const Key('records-row-cs-17'));
      expect(find.descendant(of: row, matching: find.text('هيفاء عبدالله الزهراني')), findsOneWidget);
      expect(find.descendant(of: row, matching: find.byKey(const Key('consent-status-signed'))), findsOneWidget);
      expect(find.descendant(of: row, matching: find.byKey(const Key('records-signed'))), findsOneWidget);
      expect(find.descendant(of: row, matching: find.byKey(const Key('records-created'))), findsOneWidget);

      await tester.enterText(find.byKey(const Key('records-search')), 'DC-2030');
      await pumpUntil(tester, find.byKey(const Key('records-no-match')));
      await tester.tap(find.byKey(const Key('records-no-match-clear')));
      await pumpUntil(tester, find.byKey(const Key('records-list')));
      expect(find.byType(ConsentRow), findsWidgets);
    });

    testWidgets('the filter sheet: statuses and GA, shown as chips with a count; a chip removes its filter', (tester) async {
      await pumpFeature(tester, location: ConsentRoutes.records, consents: history());
      await pumpUntil(tester, find.byKey(const Key('records-list')));
      expect(find.byKey(const Key('records-chips')), findsNothing);

      await tester.tap(find.byKey(const Key('records-filters')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('search-sheet')), findsOneWidget);
      await tester.tap(find.byKey(const Key('search-status-signed')));
      await tester.tap(find.byKey(const Key('search-status-withdrawn')));
      await tester.pump();
      await tester.scrollUntilVisible(find.byKey(const Key('search-ga')), 200, scrollable: sheetScroll());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('search-ga-with')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('search-apply')));
      await tester.pumpAndSettle();

      expect(shown(tester).map((c) => c.id), ['cs-7']);
      expect(find.byKey(const Key('records-chip-status')), findsOneWidget);
      expect(find.text('الحالة: موقّع، مسحوب'), findsOneWidget);
      expect(find.byKey(const Key('records-chip-ga')), findsOneWidget);
      expect(find.text('2'), findsOneWidget, reason: 'two filters set');

      // Removing the GA chip keeps the statuses.
      await tester.ensureVisible(find.byKey(const Key('records-chip-ga')));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byKey(const Key('records-chip-ga')), matching: find.byType(Icon)).last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('records-chip-ga')), findsNothing);
      expect(shown(tester).every((c) => c.status == ConsentStatus.signed || c.status == ConsentStatus.withdrawn), isTrue);
      expect(shown(tester).first.id, 'cs-17');

      await tester.tap(find.byKey(const Key('records-chips-clear')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('records-chips')), findsNothing);
      expect(shown(tester).first.id, 'cs-4', reason: 'the drafts are back');
    });

    testWidgets('the age range is checked; a valid one becomes a chip', (tester) async {
      await pumpFeature(tester, location: ConsentRoutes.records, consents: history());
      await pumpUntil(tester, find.byKey(const Key('records-list')));
      await tester.tap(find.byKey(const Key('records-filters')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.byKey(const Key('search-age-max')), 200, scrollable: sheetScroll());
      await tester.pumpAndSettle();
      await tester.enterText(find.descendant(of: find.byKey(const Key('search-age-min')), matching: find.byType(EditableText)), '50');
      await tester.enterText(find.descendant(of: find.byKey(const Key('search-age-max')), matching: find.byType(EditableText)), '40');
      await tester.tap(find.byKey(const Key('search-apply')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('search-age-error')), findsOneWidget);
      await tester.enterText(find.descendant(of: find.byKey(const Key('search-age-max')), matching: find.byType(EditableText)), '٦٥');
      await tester.tap(find.byKey(const Key('search-apply')));
      await tester.pumpAndSettle();
      expect(find.text('عمر المريض: من 50 إلى 65'), findsOneWidget);
      expect(shown(tester).map((c) => c.id), ['cs-15', 'cs-9', 'cs-5']);
    });

    testWidgets('sort by signing date', (tester) async {
      await pumpFeature(tester, location: ConsentRoutes.records, consents: history());
      await pumpUntil(tester, find.byKey(const Key('records-list')));
      expect(shown(tester).first.id, 'cs-4');
      await tester.tap(find.byKey(const Key('records-sort')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('records-sort-signed')));
      await tester.pumpAndSettle();
      expect(shown(tester).first.id, 'cs-17');
      expect(find.text('الأحدث توقيعاً'), findsOneWidget);
    });

    testWidgets('pages load as the list scrolls (cursor paging)', (tester) async {
      await pumpFeature(tester, location: ConsentRoutes.records, consents: history(pageSize: 5));
      await pumpUntil(tester, find.byKey(const Key('records-list')));
      expect(find.byKey(const Key('records-row-cs-5')), findsNothing);
      await tester.scrollUntilVisible(find.byKey(const Key('records-row-cs-5')), 400, scrollable: find.byType(Scrollable).last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('records-row-cs-5')), findsOneWidget, reason: 'the 17th and oldest record, on the fourth page');
      expect(find.byKey(const Key('records-load-more')), findsNothing);
    });
  });
}
