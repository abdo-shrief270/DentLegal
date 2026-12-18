import 'package:dental_consent/core/settings/locale_setting.dart';
import 'package:dental_consent/features/auth/data/fake_auth_repository.dart';
import 'package:dl_core/config/core_config.dart';
import 'package:dl_core/settings/theme_setting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';

/// The language switch in settings: kept on the device under `consent.locale`, flips the layout direction, and
/// dl_core's own strings follow it.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('switching to English is remembered and turns the app left to right', (tester) async {
    final c = makeContainer();
    await startApp(tester, c);
    await signIn(tester, FakeAuthRepository.demoPhone, FakeAuthRepository.demoPassword);
    await waitFor(tester, find.text('الإعدادات'));
    expect(directionOf(tester), TextDirection.rtl);

    await tester.tap(find.text('الإعدادات'));
    await waitFor(tester, find.byKey(const Key('settings-language')));
    await tester.tap(find.byKey(const Key('language-en')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Biometric lock'), findsOneWidget);
    expect(directionOf(tester), TextDirection.ltr);
    expect((await SharedPreferences.getInstance()).getString('consent.locale'), 'en');
    expect(c.read(coreConfigProvider).strings.offline, startsWith('No internet connection'));
    expect(c.read(coreConfigProvider).strings.unlockReason('Dental Consent'), 'Unlock Dental Consent');

    // The theme setting from dl_core is stored under the app's own prefix too.
    await tester.tap(find.text('Dark'));
    await tester.pump();
    expect((await SharedPreferences.getInstance()).getString('consent.theme_mode'), 'dark');

    // Back home in English, and the next start opens in English.
    await tester.pageBack();
    await waitFor(tester, find.text('New consent'));
    expect(directionOf(tester), TextDirection.ltr);

    final again = makeContainer();
    again.read(localeSettingProvider);
    await tester.runAsync(() => again.read(localeSettingProvider.notifier).loaded);
    expect(again.read(localeSettingProvider), const Locale('en'));
    expect(again.read(themeSettingProvider), isNotNull);
  });

  testWidgets('the sign-in screen switches language too, and back to Arabic', (tester) async {
    final c = makeContainer();
    await startApp(tester, c);
    await waitFor(tester, find.text('English'));
    await tester.tap(find.text('English'));
    await tester.pump();
    expect(find.text('Informed-consent documents for dental clinics'), findsOneWidget);
    expect(directionOf(tester), TextDirection.ltr);

    await tester.tap(find.text('العربية'));
    await tester.pump();
    expect(directionOf(tester), TextDirection.rtl);
    expect((await SharedPreferences.getInstance()).getString('consent.locale'), 'ar');
    expect(c.read(coreConfigProvider).strings.offline, startsWith('لا يوجد اتصال بالإنترنت'));
  });

  testWidgets('the offline notice from dl_core is in the chosen language', (tester) async {
    SharedPreferences.setMockInitialValues({'consent.locale': 'en'});
    await startApp(tester, makeContainer(online: false));
    await waitFor(tester, find.textContaining('No internet connection'));
    expect(directionOf(tester), TextDirection.ltr);
  });
}
