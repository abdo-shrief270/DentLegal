import 'package:dentlegal/app_overrides.dart';
import 'package:dl_core/connectivity/connectivity.dart';
import 'package:dl_core/security/app_lock.dart';
import 'package:dl_core/security/biometrics.dart';
import 'package:dl_core/settings/theme_setting.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flows/consult_flow.dart';

class _NoBiometrics implements Biometrics {
  @override
  Future<bool> available() async => false;

  @override
  Future<bool> authenticate(String reason) async => false;
}

/// Dark mode (kept on the device) and the offline notice.
void main() {
  ProviderContainer make({bool online = true}) => ProviderContainer(
    overrides: [
      ...dentLegalOverrides,
      biometricsProvider.overrideWithValue(_NoBiometrics()),
      lockSettingsProvider.overrideWithValue(MemoryLockSettings(false)),
      onlineProvider.overrideWith((ref) => Stream.value(online)),
    ],
  );

  Brightness shown(WidgetTester tester) => Theme.of(tester.element(find.byType(Scaffold).first)).brightness;

  testWidgets('dark mode repaints every screen and is remembered on the device', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final c = make();
    addTearDown(c.dispose);
    await startApp(tester, c);
    await waitFor(tester, find.text('تسجيل الدخول'));
    expect(shown(tester), Brightness.light);
    final lightBg = AppColors.bg;

    await c.read(themeSettingProvider.notifier).set(ThemeMode.dark);
    await tester.pump();

    expect(shown(tester), Brightness.dark);
    expect(AppColors.isDark, isTrue);
    expect(AppColors.bg, isNot(lightBg));
    expect((await SharedPreferences.getInstance()).getString('dentlegal.theme_mode'), 'dark');

    // A new start of the app reads the choice back.
    final again = ProviderContainer();
    addTearDown(again.dispose);
    again.read(themeSettingProvider);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    expect(again.read(themeSettingProvider), ThemeMode.dark);

    await c.read(themeSettingProvider.notifier).set(ThemeMode.light);
    await tester.pump();
    expect(AppColors.isDark, isFalse);
  });

  testWidgets('without a network a notice shows over the screens', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final c = make(online: false);
    addTearDown(c.dispose);
    await startApp(tester, c);
    await waitFor(tester, find.textContaining('لا يوجد اتصال بالإنترنت'));
  });
}
