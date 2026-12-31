import 'package:dental_consent/features/auth/data/fake_auth_repository.dart';
import 'package:dental_consent/features/auth/presentation/auth_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';

/// Sign-in with the DentLegal account on fake data: refusals, then the demo account through the entitlement check to
/// the dashboard and a «coming soon» section.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('opens on sign-in in Arabic, right to left', (tester) async {
    await startApp(tester, makeContainer());
    await waitFor(tester, find.text('تسجيل الدخول'));
    expect(find.text('Dental Consent'), findsOneWidget);
    expect(find.text('إقرارات الموافقة المستنيرة لعيادات الأسنان'), findsOneWidget);
    expect(directionOf(tester), TextDirection.rtl);
  });

  testWidgets('empty fields, wrong details and a not-activated account are refused with localised messages', (tester) async {
    final c = makeContainer();
    await startApp(tester, c);
    await waitFor(tester, find.byKey(const Key('sign-in-submit')));

    await tester.tap(find.byKey(const Key('sign-in-submit')));
    await tester.pump();
    expect(find.text('هذا الحقل مطلوب.'), findsNWidgets(2));

    await signIn(tester, FakeAuthRepository.demoPhone, 'wrong-password');
    await waitFor(tester, find.text('بيانات الدخول غير صحيحة.'));
    expect(c.read(authControllerProvider), isNull);

    await signIn(tester, '0${FakeAuthRepository.demoNotActivePhone}', FakeAuthRepository.demoPassword);
    await waitFor(tester, find.textContaining('فعّله أولًا من تطبيق DentLegal'));
    expect(c.read(authControllerProvider), isNull);
  });

  testWidgets('the demo account signs in, passes the entitlement check and opens the dashboard', (tester) async {
    final c = makeContainer();
    await startApp(tester, c);

    await signIn(tester, FakeAuthRepository.demoEmail, FakeAuthRepository.demoPassword);
    await waitFor(tester, find.text('مرحبًا، د. أحمد بن سعد الغامدي'));
    expect(c.read(authControllerProvider)?.phone, FakeAuthRepository.demoPhone);
    for (final title in ['إقرار جديد', 'السجلات', 'المرضى', 'النماذج', 'الإعدادات']) {
      expect(find.text(title), findsOneWidget);
    }

    // Records lists the fake data's synthetic records, with the search and its filters; no rail on a phone.
    await tester.tap(find.text('السجلات'));
    await waitFor(tester, find.byKey(const Key('records-list')));
    expect(find.byKey(const Key('records-search')), findsOneWidget);
    expect(find.byKey(const Key('records-filters')), findsOneWidget);
    expect(find.byKey(const Key('app-rail')), findsNothing);
  });

  testWidgets('the patients and templates cards open their screens', (tester) async {
    final c = makeContainer();
    await startApp(tester, c);
    await signIn(tester, FakeAuthRepository.demoPhone, FakeAuthRepository.demoPassword);
    await waitFor(tester, find.text('المرضى'));

    await tester.tap(find.text('المرضى'));
    await waitFor(tester, find.byKey(const Key('patient-search')));
    expect(find.text('قريبًا'), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('patient-search')), findsNothing);

    await tester.tap(find.text('النماذج'));
    await waitFor(tester, find.byKey(const Key('library-specialties')));
    expect(find.text('علاج جذور الأسنان'), findsOneWidget);
  });
}
