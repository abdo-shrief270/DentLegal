import 'package:dental_consent/features/auth/data/fake_auth_repository.dart';
import 'package:dental_consent/features/home/presentation/app_shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';

/// Tablet and desktop layouts (plan §9.3, C9.3) in the whole app on fake data: from 900 wide a navigation rail and
/// two panes for records and patients; on a phone neither. Synthetic data.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> signedIn(WidgetTester tester, Size size) async {
    final c = makeContainer();
    await startApp(tester, c);
    // The window (MediaQuery) as well as the surface: the layouts follow the window's width.
    await tester.binding.setSurfaceSize(size);
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pump();
    await signIn(tester, FakeAuthRepository.demoEmail, FakeAuthRepository.demoPassword);
    await waitFor(tester, find.text('مرحبًا، د. أحمد بن سعد الغامدي'));
  }

  test('the rail selects the section a path is under', () {
    expect(AppShell.indexFor('/home'), 0);
    expect(AppShell.indexFor('/home/records'), 1);
    expect(AppShell.indexFor('/home/records/cs-1/preview'), 1);
    expect(AppShell.indexFor('/home/patients/p-001'), 2);
    expect(AppShell.indexFor('/home/templates'), 3);
    expect(AppShell.indexFor('/settings'), 4);
    expect(AppShell.indexFor('/home/new-consent'), -1);
    expect(AppShell.indexFor('/home/recordsx'), -1);
  });

  testWidgets('iPad landscape (1180×820): the rail, and records and patients in two panes', (tester) async {
    await signedIn(tester, const Size(1180, 820));
    expect(find.byKey(const Key('app-rail')), findsOneWidget);

    await tester.tap(find.byKey(const Key('app-rail-records')));
    await waitFor(tester, find.byKey(const Key('records-list')));
    expect(find.text('اختر إقراراً من القائمة لعرض تفاصيله.'), findsOneWidget);
    expect(tester.getSize(find.byKey(const Key('records-search'))).width, lessThan(400));

    await tester.tap(find.byKey(const Key('records-row-cs-4')));
    await waitFor(tester, find.byKey(const Key('consent-detail-preview')));
    // The list stays beside the record; the record's pane has no back button.
    expect(find.byKey(const Key('records-search')), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    expect(find.text('التنظيف العميق للجذور'), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const Key('consent-detail-preview'))).dx, lessThan(tester.getTopLeft(find.byKey(const Key('records-search'))).dx));

    // Another record replaces it in the pane.
    await tester.tap(find.byKey(const Key('records-row-cs-1')));
    await waitFor(tester, find.text('علاج قناة الجذر'));
    expect(find.text('التنظيف العميق للجذور'), findsNothing);

    await tester.tap(find.byKey(const Key('app-rail-patients')));
    await waitFor(tester, find.byKey(const Key('patient-search')));
    expect(find.text('اختر مريضاً من النتائج لعرض ملفه.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('patient-search')), 'نورة');
    await waitFor(tester, find.byKey(const Key('patient-card-p-004')));
    await tester.tap(find.byKey(const Key('patient-card-p-004')));
    await waitFor(tester, find.byKey(const Key('patient-name')));
    expect(find.byKey(const Key('patient-search')), findsOneWidget);
    await waitFor(tester, find.byKey(const Key('patient-sheets')));

    // Back to the dashboard from the rail.
    await tester.tap(find.byKey(const Key('app-rail-home')));
    await tester.pumpAndSettle();
    expect(find.text('مرحبًا، د. أحمد بن سعد الغامدي'), findsOneWidget);
    expect(find.byKey(const Key('patient-search')), findsNothing);
  });

  testWidgets('phone (390×844): no rail; a record opens on its own screen', (tester) async {
    await signedIn(tester, const Size(390, 844));
    expect(find.byKey(const Key('app-rail')), findsNothing);
    await tester.tap(find.text('السجلات'));
    await waitFor(tester, find.byKey(const Key('records-list')));
    expect(find.text('اختر إقراراً من القائمة لعرض تفاصيله.'), findsNothing);
    await tester.tap(find.byKey(const Key('records-row-cs-4')));
    await waitFor(tester, find.byKey(const Key('consent-detail-preview')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('records-search')), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
  });
}
