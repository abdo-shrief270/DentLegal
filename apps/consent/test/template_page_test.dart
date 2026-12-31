import 'package:dental_consent/features/library/data/fake_library_repository.dart';
import 'package:dental_consent/features/library/domain/library_models.dart';
import 'package:dental_consent/features/library/presentation/library_providers.dart';
import 'package:dental_consent/features/library/presentation/library_routes.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';

/// The read-only template page on a phone (stacked) and a tablet (the template's layout, with a toggle), and the
/// browse path. The data is the back end's demo templates (fake_library_data.dart).
void main() {
  const endo = 'tp-DEMO-ENDO-RCT';
  // The endodontics demo served as published, to see the non-draft page.
  final published = [
    libraryRepositoryProvider.overrideWithValue(const FakeLibraryRepository(latencyMs: 0, published: {'DEMO-ENDO-RCT'})),
  ];
  final drafts = [libraryRepositoryProvider.overrideWithValue(const FakeLibraryRepository(latencyMs: 0))];
  Finder section(int n, [String id = endo]) => find.byKey(Key('library-section-$id-s$n'));
  Finder inSection(int n, Finder f, [String id = endo]) => find.descendant(of: section(n, id), matching: f);

  testWidgets('phone: stacked; version, approval date, section labels, conditions and edit policies', (tester) async {
    await pumpFeature(tester, location: LibraryRoutes.template(endo), overrides: published);
    await pumpUntil(tester, find.byKey(const Key('library-template')));
    final scrollable = find.byType(Scrollable).last;

    expect(find.text('Root canal treatment consent (demo template)'), findsOneWidget);
    expect(find.text('الإصدار 1'), findsOneWidget);
    expect(find.text('اعتُمد بتاريخ \u20662026-12-01\u2069'), findsOneWidget);
    expect(find.byKey(const Key('library-draft-badge')), findsNothing);
    expect(find.byKey(const Key('library-draft-banner')), findsNothing);
    expect(find.byKey(const Key('library-layout-toggle')), findsNothing);
    expect(find.byKey(const Key('library-side-by-side')), findsNothing);
    expect(find.byKey(const Key('library-stacked')), findsWidgets);

    expect(inSection(1, find.text('وصف الإجراء')), findsOneWidget);
    expect(inSection(1, find.byKey(const Key('library-policy-additionOnly'))), findsOneWidget);
    expect(find.textContaining('مسودة تجريبية غير معتمدة', findRichText: true), findsOneWidget);
    expect(find.textContaining('Synthetic draft, not approved', findRichText: true), findsOneWidget);

    for (final (n, label, policy) in [
      (2, 'الفوائد', 'editable'),
      (3, 'المخاطر والمضاعفات', 'deletionRestricted'),
      (5, 'عواقب رفض العلاج', 'locked'),
      (6, 'تعليمات ما بعد العلاج', 'editable'),
    ]) {
      await tester.scrollUntilVisible(section(n), 250, scrollable: scrollable);
      expect(inSection(n, find.text(label)), findsOneWidget, reason: label);
      expect(inSection(n, find.byKey(Key('library-policy-$policy'))), findsOneWidget, reason: label);
    }
    await tester.scrollUntilVisible(section(7), 250, scrollable: scrollable);
    expect(inSection(7, find.text('التخدير الموضعي')), findsOneWidget);
    expect(inSection(7, find.byKey(const Key('library-condition-la'))), findsOneWidget);
    await tester.scrollUntilVisible(section(8), 250, scrollable: scrollable);
    expect(inSection(8, find.byKey(const Key('library-condition-radiography'))), findsOneWidget);
    await tester.scrollUntilVisible(section(9), 250, scrollable: scrollable);
    expect(inSection(9, find.text('إقرار المريض')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet: a side_by_side template starts side by side; the toggle stacks it', (tester) async {
    await pumpFeature(tester, location: LibraryRoutes.template(endo), overrides: published, size: tabletSize, locale: const Locale('en'));
    await pumpUntil(tester, find.byKey(const Key('library-template')));

    expect(find.byKey(const Key('library-layout-toggle')), findsOneWidget);
    expect(find.byKey(const Key('library-side-by-side')), findsWidgets);
    expect(find.text('Version 1'), findsOneWidget);
    final ar = tester.getTopLeft(find.byKey(const Key('library-body-ar')).first);
    final en = tester.getTopLeft(find.byKey(const Key('library-body-en')).first);
    expect(ar.dy, en.dy);
    expect(ar.dx, lessThan(en.dx), reason: 'English UI: the Arabic column comes first, on the left');

    await tester.tap(find.text('Stacked'));
    await tester.pump();
    expect(find.byKey(const Key('library-side-by-side')), findsNothing);
    final ar2 = tester.getTopLeft(find.byKey(const Key('library-body-ar')).first);
    final en2 = tester.getTopLeft(find.byKey(const Key('library-body-en')).first);
    expect(en2.dy, greaterThan(ar2.dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet: a sequential template starts stacked; the toggle puts it side by side', (tester) async {
    await pumpFeature(tester, location: LibraryRoutes.template('tp-DEMO-GEN-EXTRACTION'), overrides: drafts, size: tabletSize);
    await pumpUntil(tester, find.byKey(const Key('library-template')));
    expect(find.byKey(const Key('library-side-by-side')), findsNothing);
    await tester.tap(find.text('جنبًا إلى جنب'));
    await tester.pump();
    expect(find.byKey(const Key('library-side-by-side')), findsWidgets);
  });

  testWidgets('a draft shows the badge, the banner and the watermark; GA and the minor condition are flagged', (tester) async {
    await pumpFeature(tester, location: LibraryRoutes.template('tp-DEMO-GA'), overrides: drafts);
    await pumpUntil(tester, find.byKey(const Key('library-template')));
    expect(find.byKey(const Key('library-draft-badge')), findsOneWidget);
    expect(find.text('مسودة'), findsOneWidget);
    expect(find.byKey(const Key('library-draft-banner')), findsOneWidget);
    expect(find.text('مسودة غير معتمدة · DRAFT – NOT APPROVED'), findsOneWidget);
    expect(find.byKey(const Key('library-draft-watermark')), findsOneWidget);
    expect(find.text('تخدير عام'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('library-condition-minor')), 250, scrollable: find.byType(Scrollable).last);
    expect(find.text('وليّ الأمر أو الممثل النظامي'), findsOneWidget);
  });

  testWidgets('a template not published for this clinic (409) says so', (tester) async {
    await pumpFeature(tester, location: LibraryRoutes.template('t-x'), overrides: [libraryRepositoryProvider.overrideWithValue(_Refusing())]);
    await pumpUntil(tester, find.byKey(const Key('library-error')));
    expect(find.text('لم يُعتمد هذا النموذج بعد، فلا يمكن عرضه في هذه العيادة.'), findsOneWidget);
  });

  testWidgets('no clinic membership (403) says so on the library', (tester) async {
    await pumpFeature(tester, location: LibraryRoutes.root, overrides: [libraryRepositoryProvider.overrideWithValue(_Refusing())]);
    await pumpUntil(tester, find.byKey(const Key('library-error')));
    expect(find.text('اختر عيادة أنت عضو فعّال فيها للوصول إلى المرضى والنماذج.'), findsOneWidget);
  });

  testWidgets('browse: specialty → procedure → template, and the general forms', (tester) async {
    final router = await pumpFeature(tester, location: LibraryRoutes.root, overrides: drafts);
    await pumpUntil(tester, find.byKey(const Key('library-specialties')));
    await tester.tap(find.text('علاج جذور الأسنان'));
    await pumpUntil(tester, find.byKey(const Key('library-procedures')));
    expect(find.text('إعادة علاج قناة الجذر'), findsOneWidget);
    expect(find.text('لا يوجد نموذج بعد'), findsWidgets);
    await tester.tap(find.text('علاج قناة الجذر'));
    await pumpUntil(tester, find.byKey(const Key('library-template')));
    expect(find.text('Root canal treatment consent (demo template)'), findsOneWidget);

    router.go(LibraryRoutes.general);
    await pumpUntil(tester, find.byKey(const Key('library-template-tp-DEMO-GA')));
    expect(find.text('تخدير عام'), findsOneWidget);
  });
}

/// The library refusing as the API does: `template_not_published` for a template, `clinic_membership_required`
/// for the lists.
class _Refusing implements LibraryRepository {
  static const _noClinic = ApiError('clinic_membership_required', 'x', status: 403);

  @override
  Future<List<Specialty>> specialties() async => throw _noClinic;

  @override
  Future<List<Procedure>> procedures(String specialtyId) async => throw _noClinic;

  @override
  Future<List<TemplateSummary>> templates({String? kind, String? specialtyId, String? q}) async => throw _noClinic;

  @override
  Future<TemplateDetail> template(String id) async => throw const ApiError('template_not_published', 'x', status: 409);
}
