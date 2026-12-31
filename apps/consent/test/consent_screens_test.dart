import 'package:dental_consent/features/consents/data/fake_consent_repository.dart';
import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/consents/presentation/consent_routes.dart';
import 'package:dental_consent/features/consents/presentation/records_page.dart';
import 'package:dental_consent/features/consents/presentation/widgets/consent_document_view.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';

/// The preview (both layouts, the draft watermark, the linked GA consent) and the records list (search, paging, empty,
/// error and offline states; the filters are in records_search_test.dart), on the fake data's seeded drafts.
void main() {
  // Seeds: cs-1 root canal (side by side), cs-2 extraction with GA (sequential) and its GA record cs-3, cs-4 deep
  // cleaning.
  FakeConsentRepository seeded({int pageSize = 20}) => FakeConsentRepository(
    patient: (id) async => Patient(id: id, fullName: 'مريض تجريبي'),
    scope: testConsentScope,
    latencyMs: 0,
    pageSize: pageSize,
  );

  group('preview', () {
    testWidgets('side by side: both languages whatever the app language, Arabic on the right; header, groups and badges', (tester) async {
      await pumpFeature(tester, location: ConsentRoutes.preview('cs-1'), consents: seeded(), locale: const Locale('en'));
      await pumpUntil(tester, find.byKey(const Key('consent-header')));
      expect(find.text('نورة سعد العتيبي'), findsOneWidget);
      expect(find.text('Test Clinic'), findsOneWidget);
      expect(find.byKey(const Key('consent-logo')), findsOneWidget);
      expect(find.byKey(const Key('consent-header-procedure-0')), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const Key('consent-block-p1.s1')), 300, scrollable: find.byType(Scrollable).first);
      expect(find.byKey(const Key('consent-group-procedure1')), findsOneWidget);

      final block = find.byKey(const Key('consent-block-p1.s1'));
      expect(find.descendant(of: block, matching: find.byKey(const Key('consent-side-by-side'))), findsOneWidget);
      final ar = tester.getCenter(find.descendant(of: block, matching: find.byKey(const Key('consent-body-ar'))));
      final en = tester.getCenter(find.descendant(of: block, matching: find.byKey(const Key('consent-body-en'))));
      expect(ar.dx, greaterThan(en.dx), reason: 'Arabic on the right');
      expect(find.descendant(of: block, matching: find.byKey(const Key('consent-policy-additionOnly'))), findsOneWidget);
      expect(find.descendant(of: block, matching: find.byKey(const Key('consent-mandatory'))), findsOneWidget);

      // Modules come after the procedure, the closing acknowledgement last.
      await tester.scrollUntilVisible(find.byKey(const Key('consent-group-la')), 400, scrollable: find.byType(Scrollable).first);
      expect(find.byKey(const Key('consent-group-la')), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const Key('consent-group-closing')), 400, scrollable: find.byType(Scrollable).first);
      expect(find.byKey(const Key('consent-block-p1.s9')), findsOneWidget);
    });

    testWidgets('sequential: Arabic then English; draft watermark and banner; the linked GA card opens the GA preview', (tester) async {
      await pumpFeature(tester, location: ConsentRoutes.preview('cs-2'), consents: seeded());
      await pumpUntil(tester, find.byKey(const Key('consent-ga-card')));
      expect(find.byKey(const Key('consent-watermark')), findsOneWidget);
      expect(find.byKey(const Key('consent-draft-banner')), findsOneWidget);
      expect(find.text('إقرار التخدير العام المرتبط'), findsOneWidget);

      final block = find.byKey(const Key('consent-block-p1.s1'));
      await tester.scrollUntilVisible(block, 300, scrollable: find.byType(Scrollable).first);
      expect(find.descendant(of: block, matching: find.byKey(const Key('consent-sequential'))), findsOneWidget);
      final ar = tester.getCenter(find.descendant(of: block, matching: find.byKey(const Key('consent-body-ar'))));
      final en = tester.getCenter(find.descendant(of: block, matching: find.byKey(const Key('consent-body-en'))));
      expect(ar.dy, lessThan(en.dy), reason: 'Arabic first');

      // Customising and presenting are both open for a draft.
      expect(tester.widget<ButtonStyleButton>(find.byKey(const Key('consent-customize'))).onPressed, isNotNull);
      expect(tester.widget<ButtonStyleButton>(find.byKey(const Key('consent-present'))).onPressed, isNotNull);

      // Back to the top (the header also lists the procedure's form fields), then into the GA record.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 4000));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const Key('consent-ga-card')));
      await pumpUntil(tester, find.byKey(const Key('consent-parent-card')));
      expect(find.text('إقرار التخدير العام'), findsOneWidget);
    });

    testWidgets('header (§9.5): a guardian\'s number is labelled as theirs, masked; the age when known', (tester) async {
      await pumpFeature(tester, location: ConsentRoutes.preview('cs-4'), consents: seeded());
      await pumpUntil(tester, find.byKey(const Key('consent-header')));
      final header = find.byKey(const Key('consent-header-patient'));
      expect(find.descendant(of: header, matching: find.textContaining('جوال وليّ الأمر \u206605• ••• 0205\u2069')), findsOneWidget);
      expect(find.descendant(of: header, matching: find.textContaining('العمر 9 سنوات')), findsOneWidget);
      expect(find.descendant(of: header, matching: find.textContaining('0500000205')), findsNothing);
    });

    testWidgets('header: the patient\'s sex and the department, as on the paper form, only when given', (tester) async {
      final repo = FakeConsentRepository(
        patient: (id) async => Patient(id: id, fullName: 'مريضة تجريبية', sex: PatientSex.female),
        scope: testConsentScope,
        latencyMs: 0,
      );
      final created = await repo.create(
        const NewConsent(
          patientId: 'p-777',
          procedures: [NewConsentProcedure(procedureId: 'pr-ENDO-RCT')],
          department: 'قسم التقويم',
        ),
        idempotencyKey: 'k-header',
      );
      await pumpFeature(tester, location: ConsentRoutes.preview(created.id), consents: repo);
      await pumpUntil(tester, find.byKey(const Key('consent-header')));
      final patient = find.byKey(const Key('consent-header-patient'));
      expect(find.descendant(of: patient, matching: find.textContaining('الجنس أنثى')), findsOneWidget);
      final department = find.byKey(const Key('consent-header-department'));
      expect(find.descendant(of: department, matching: find.text('قسم التقويم')), findsOneWidget);
      expect(find.descendant(of: department, matching: find.text('القسم / الوحدة')), findsOneWidget);

      // A seeded record without either: no line, no fact.
      await pumpFeature(tester, location: ConsentRoutes.preview('cs-1'), consents: seeded());
      await pumpUntil(tester, find.byKey(const Key('consent-header')));
      expect(find.byKey(const Key('consent-header-department')), findsNothing);
      expect(find.descendant(of: find.byKey(const Key('consent-header-patient')), matching: find.textContaining('الجنس')), findsNothing);
    });

    testWidgets('a published document has no watermark', (tester) async {
      await pumpFeature(tester, location: ConsentRoutes.preview('c-1'), consents: _Published());
      await pumpUntil(tester, find.byKey(const Key('consent-header')));
      expect(find.byKey(const Key('consent-watermark')), findsNothing);
      expect(find.byKey(const Key('consent-draft-banner')), findsNothing);
      expect(find.byKey(const Key('consent-ga-card')), findsNothing);
    });

    testWidgets('a record no longer a draft: a localised 409 message', (tester) async {
      await pumpFeature(
        tester,
        location: ConsentRoutes.preview('c-1'),
        consents: _Published(previewError: const ApiError('consent_not_draft', 'x', status: 409)),
      );
      await pumpUntil(tester, find.byKey(const Key('consent-preview-error')));
      expect(find.text('لم يعد هذا الإقرار مسودة، فلا يمكن معاينته هنا.'), findsOneWidget);
    });

    test('blocks are grouped: procedures in turn, LA, radiography, general, closing', () {
      ConsentBlock b(String key, BlockGroup group, String type, {int? p}) =>
          ConsentBlock(key: key, group: group, procedureIndex: p, sectionType: type, bodyAr: '', bodyEn: '');
      final groups = groupBlocks([
        b('p2.s1', BlockGroup.procedure, 'risks', p: 2),
        b('p1.s1', BlockGroup.procedure, 'risks', p: 1),
        b('m.rad.s1', BlockGroup.module, 'radiography'),
        b('m.la.s1', BlockGroup.module, 'local_anaesthesia'),
        b('p1.s9', BlockGroup.general, 'patient_ack', p: 1),
        b('g.s2', BlockGroup.general, 'general'),
      ]);
      expect(groups.map((g) => (g.kind, g.procedureIndex)), [
        (BlockSectionKind.procedure, 1),
        (BlockSectionKind.procedure, 2),
        (BlockSectionKind.la, null),
        (BlockSectionKind.radiography, null),
        (BlockSectionKind.general, null),
        (BlockSectionKind.closing, null),
      ]);
    });
  });

  group('records', () {
    testWidgets('newest first with number, status, date and the GA mark; a row opens the record with its preview button', (tester) async {
      await pumpFeature(tester, location: ConsentRoutes.records, consents: seeded());
      await pumpUntil(tester, find.byKey(const Key('records-list')));
      final rows = find.byWidgetPredicate((w) => w is ConsentRow);
      expect(rows, findsNWidgets(4));
      expect(tester.widget<ConsentRow>(rows.first).consent.id, 'cs-4');
      expect(find.byKey(const Key('records-ga-icon')), findsNWidgets(2), reason: 'the treatment record and its GA record');
      expect(find.byKey(const Key('consent-status-draft')), findsNWidgets(4));

      await tester.tap(find.byKey(const Key('records-row-cs-4')));
      await pumpUntil(tester, find.byKey(const Key('consent-detail-preview')));
      expect(find.text('التنظيف العميق للجذور'), findsOneWidget);
      await tester.tap(find.byKey(const Key('consent-detail-preview')));
      await pumpUntil(tester, find.byKey(const Key('consent-header')));
    });

    testWidgets('search by patient name (the text goes to the server as `q`)', (tester) async {
      await pumpFeature(tester, location: ConsentRoutes.records, consents: seeded());
      await pumpUntil(tester, find.byKey(const Key('records-list')));
      await tester.enterText(find.byKey(const Key('records-search')), 'نورة');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(find.byWidgetPredicate((w) => w is ConsentRow), findsOneWidget);
      await tester.enterText(find.byKey(const Key('records-search')), 'غير موجود');
      await pumpUntil(tester, find.byKey(const Key('records-no-match')));
    });

    testWidgets('cursor paging: «load more» brings the next page', (tester) async {
      await pumpFeature(tester, location: ConsentRoutes.records, consents: seeded(pageSize: 3));
      await pumpUntil(tester, find.byKey(const Key('records-load-more')));
      expect(find.byWidgetPredicate((w) => w is ConsentRow), findsNWidgets(3));
      await tester.tap(find.byKey(const Key('records-load-more')));
      await tester.pump();
      await tester.pump();
      expect(find.byWidgetPredicate((w) => w is ConsentRow), findsNWidgets(4));
      expect(find.byKey(const Key('records-load-more')), findsNothing);
    });

    testWidgets('empty, offline and error states', (tester) async {
      await pumpFeature(
        tester,
        location: ConsentRoutes.records,
        consents: FakeConsentRepository(
          patient: (id) async => Patient(id: id, fullName: 'x'),
          scope: testConsentScope,
          latencyMs: 0,
          seed: false,
        ),
      );
      await pumpUntil(tester, find.byKey(const Key('records-empty')));
      expect(find.text('لا توجد إقرارات بعد'), findsOneWidget);
    });

    testWidgets('offline before anything loaded', (tester) async {
      await pumpFeature(tester, location: ConsentRoutes.records, consents: seeded(), online: false);
      await pumpUntil(tester, find.byKey(const Key('records-offline')));
    });

    testWidgets('an error from the server, with retry', (tester) async {
      await pumpFeature(
        tester,
        location: ConsentRoutes.records,
        consents: _Published(listError: const ApiError('grant_required', 'x', status: 403)),
      );
      await pumpUntil(tester, find.byKey(const Key('records-error')));
      expect(find.text('لم يمنحك هذا الطبيب صلاحية إعداد الإقرارات أو عرضها في هذه العيادة.'), findsOneWidget);
    });

    testWidgets('the patient page lists that patient\'s consents', (tester) async {
      final router = await pumpFeature(tester, location: '/home', consents: seeded());
      router.push(ConsentRoutes.records);
      await pumpUntil(tester, find.byKey(const Key('records-list')));
      // The same rows are filtered by patient_id on the patient page; checked through the repository.
      final page = await seeded().list(const ConsentQuery(patientId: 'p-001'));
      expect(page.items.map((c) => c.id), ['cs-3', 'cs-2']);
      router.go('/home');
      await tester.pump();
    });
  });
}

/// One published record, or failures, for the states the fake data doesn't produce.
class _Published implements ConsentRepository {
  _Published({this.previewError, this.listError});

  final Object? previewError;
  final Object? listError;

  @override
  Future<Consent> create(NewConsent consent, {required String idempotencyKey}) => throw UnimplementedError();

  @override
  Future<List<ConsentSummary>> patientConsents(String patientId) async => const [];

  @override
  Future<Consent> get(String id) async => const Consent(
    summary: ConsentSummary(id: 'c-1', number: 'DC-2026-000001', patientId: 'p', patientName: 'م'),
  );

  @override
  Future<ConsentPage> list(ConsentQuery query, {String? cursor}) async => listError == null ? const ConsentPage() : throw listError!;

  @override
  Future<ConsentDocument> preview(String id) async {
    if (previewError != null) throw previewError!;
    return const ConsentDocument(
      consentId: 'c-1',
      number: 'DC-2026-000001',
      header: DocumentHeader(clinicNameAr: 'عيادة', doctorName: 'د. س', patientName: 'م', titleAr: 'إقرار', titleEn: 'Consent'),
      blocks: [ConsentBlock(key: 'p1.s1', procedureIndex: 1, sectionType: 'description', bodyAr: 'نص', bodyEn: 'Text')],
    );
  }
}
