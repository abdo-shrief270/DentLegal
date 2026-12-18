import 'package:dental_consent/features/library/data/fake_library_repository.dart';
import 'package:dental_consent/features/library/presentation/library_providers.dart';
import 'package:dental_consent/features/library/presentation/library_routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';

/// The read-only template page on a phone (stacked) and a tablet (side by side with a toggle), and the browse path.
void main() {
  final overrides = [libraryRepositoryProvider.overrideWithValue(const FakeLibraryRepository(latencyMs: 0))];

  testWidgets('phone: both languages stacked, version, section labels, LA/radiography badges, edit policies', (tester) async {
    await pumpFeature(tester, location: LibraryRoutes.template('tp-endo-rct'), overrides: overrides);
    await pumpUntil(tester, find.byKey(const Key('library-template')));

    expect(find.text('إقرار علاج العصب (قناة الجذر)'), findsWidgets);
    expect(find.text('Root canal treatment consent'), findsOneWidget);
    expect(find.text('الإصدار 2'), findsOneWidget);
    expect(find.byKey(const Key('library-draft-badge')), findsNothing);
    expect(find.byKey(const Key('library-draft-banner')), findsNothing);
    expect(find.byKey(const Key('library-layout-toggle')), findsNothing);
    expect(find.byKey(const Key('library-side-by-side')), findsNothing);
    expect(find.byKey(const Key('library-stacked')), findsWidgets);
    expect(find.text('وصف الإجراء'), findsOneWidget);
    expect(find.text('اعتُمد في \u20662026-12-01\u2069'), findsOneWidget);
    expect(find.textContaining('نص تجريبي للعرض فقط', findRichText: true), findsOneWidget);
    expect(find.textContaining('Sample text for the demo only', findRichText: true), findsOneWidget);
    expect(find.byKey(const Key('library-policy-locked')), findsWidgets);
    await tester.scrollUntilVisible(find.byKey(const Key('library-section-tp-endo-rct-s2')), 200, scrollable: find.byType(Scrollable).last);
    expect(
      find.descendant(of: find.byKey(const Key('library-section-tp-endo-rct-s2')), matching: find.byKey(const Key('library-policy-editable'))),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(find.byKey(const Key('library-section-tp-endo-rct-s3')), 200, scrollable: find.byType(Scrollable).last);
    expect(
      find.descendant(of: find.byKey(const Key('library-section-tp-endo-rct-s3')), matching: find.byKey(const Key('library-policy-additionOnly'))),
      findsOneWidget,
    );
    expect(find.text('المخاطر والمضاعفات'), findsOneWidget);

    await tester.scrollUntilVisible(find.byKey(const Key('library-condition-la')), 300, scrollable: find.byType(Scrollable).last);
    expect(find.text('تخدير موضعي'), findsOneWidget);
    expect(find.text('ملاحظات التخدير الموضعي'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('library-condition-radiography')), 300, scrollable: find.byType(Scrollable).last);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet: side by side by default, the toggle stacks them', (tester) async {
    await pumpFeature(tester, location: LibraryRoutes.template('tp-endo-rct'), overrides: overrides, size: tabletSize, locale: const Locale('en'));
    await pumpUntil(tester, find.byKey(const Key('library-template')));

    expect(find.byKey(const Key('library-layout-toggle')), findsOneWidget);
    expect(find.byKey(const Key('library-side-by-side')), findsWidgets);
    expect(find.text('Version 2'), findsOneWidget);
    // Arabic and English of one section sit on the same line.
    final ar = tester.getTopLeft(find.byKey(const Key('library-body-ar')).first);
    final en = tester.getTopLeft(find.byKey(const Key('library-body-en')).first);
    expect(ar.dy, en.dy);
    expect(ar.dx, lessThan(en.dx), reason: 'English UI: Arabic column first, on the left');

    await tester.tap(find.text('Stacked'));
    await tester.pump();
    expect(find.byKey(const Key('library-side-by-side')), findsNothing);
    final ar2 = tester.getTopLeft(find.byKey(const Key('library-body-ar')).first);
    final en2 = tester.getTopLeft(find.byKey(const Key('library-body-en')).first);
    expect(en2.dy, greaterThan(ar2.dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a draft shows the badge, the banner and the watermark', (tester) async {
    await pumpFeature(tester, location: LibraryRoutes.template('tp-imp-place'), overrides: overrides);
    await pumpUntil(tester, find.byKey(const Key('library-template')));
    expect(find.byKey(const Key('library-draft-badge')), findsOneWidget);
    expect(find.text('مسودة'), findsOneWidget);
    expect(find.byKey(const Key('library-draft-banner')), findsOneWidget);
    expect(find.text('مسودة غير معتمدة · DRAFT – NOT APPROVED'), findsOneWidget);
    expect(find.byKey(const Key('library-draft-watermark')), findsOneWidget);
  });

  testWidgets('browse: specialty → procedure → template', (tester) async {
    await pumpFeature(tester, location: LibraryRoutes.root, overrides: overrides);
    await pumpUntil(tester, find.byKey(const Key('library-specialties')));
    expect(find.text('النماذج العامة'), findsOneWidget);
    await tester.tap(find.text('علاج الجذور'));
    await pumpUntil(tester, find.byKey(const Key('library-procedures')));
    expect(find.text('إعادة علاج العصب'), findsOneWidget);
    expect(find.text('لا يوجد نموذج بعد'), findsWidgets);
    await tester.tap(find.text('علاج العصب (قناة الجذر)'));
    await pumpUntil(tester, find.byKey(const Key('library-template')));
    expect(find.text('Root canal treatment consent'), findsOneWidget);
  });
}
