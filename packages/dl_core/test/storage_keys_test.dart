import 'package:dl_core/api/api_config.dart';
import 'package:dl_core/api/api_providers.dart';
import 'package:dl_core/config/core_config.dart';
import 'package:dl_core/security/biometrics.dart';
import 'package:dl_core/settings/theme_setting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

/// The keys stored on the device keep DentLegal's names by default; another app gets its own prefix.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  test('token and biometric switch use the dentlegal prefix by default', () async {
    const storage = FlutterSecureStorage();
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(tokenStoreProvider).write('t-1');
    await const SecureLockSettings().setEnabled(false);

    expect(await storage.read(key: 'dentlegal.api_token'), 't-1');
    expect(await storage.read(key: 'dentlegal.biometric_lock'), 'off');
  });

  test('another app keeps its own keys', () async {
    const storage = FlutterSecureStorage();
    final c = ProviderContainer(overrides: [coreConfigProvider.overrideWithValue(const CoreConfig(keyPrefix: 'consent'))]);
    addTearDown(c.dispose);
    await c.read(tokenStoreProvider).write('t-2');
    await const SecureLockSettings(keyPrefix: 'consent').setEnabled(true);

    expect(await storage.read(key: 'consent.api_token'), 't-2');
    expect(await storage.read(key: 'consent.biometric_lock'), 'on');
    expect(await storage.read(key: 'dentlegal.api_token'), isNull);
  });

  test('the theme choice is saved under the prefix', () async {
    final c = ProviderContainer(overrides: [coreConfigProvider.overrideWithValue(const CoreConfig(keyPrefix: 'consent'))]);
    addTearDown(c.dispose);
    c.read(themeSettingProvider);
    await c.read(themeSettingProvider.notifier).set(ThemeMode.dark);
    expect((await SharedPreferences.getInstance()).getString('consent.theme_mode'), 'dark');

    final d = ProviderContainer();
    addTearDown(d.dispose);
    d.read(themeSettingProvider);
    await d.read(themeSettingProvider.notifier).set(ThemeMode.light);
    expect((await SharedPreferences.getInstance()).getString('dentlegal.theme_mode'), 'light');
  });

  test('fake data unless MOCK_DATA=false', () {
    expect(ApiConfig.mockData, isTrue);
    expect(ApiConfig.useRealApi, isFalse);
  });
}
