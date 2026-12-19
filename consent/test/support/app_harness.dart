import 'package:dental_consent/app.dart';
import 'package:dental_consent/app_overrides.dart';
import 'package:dental_consent/core/settings/locale_setting.dart';
import 'package:dental_consent/features/auth/presentation/auth_controller.dart';
import 'package:dental_consent/features/clinics/data/fake_clinic_store.dart';
import 'package:dental_consent/features/clinics/presentation/clinic_providers.dart';
import 'package:dl_core/api/api_providers.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:dl_core/connectivity/connectivity.dart';
import 'package:dl_core/security/app_lock.dart';
import 'package:dl_core/security/biometrics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The app's root container as `main` builds it, without device plugins: no biometrics, the lock off, online, the
/// token in memory, and the demo doctor's main clinic already chosen on the device (so sign-in goes straight home; pass
/// [selection] to start without a choice). [extra] adds overrides for one test.
ProviderContainer makeContainer({
  List<Override> extra = const [],
  bool online = true,
  TokenStore? tokens,
  Biometrics? biometrics,
  LockSettings? lockSettings,
  ClinicSelectionStore? selection,
}) {
  final container = ProviderContainer(
    overrides: [
      ...consentOverrides,
      biometricsProvider.overrideWithValue(biometrics ?? const NoBiometrics()),
      lockSettingsProvider.overrideWithValue(lockSettings ?? MemoryLockSettings(false)),
      onlineProvider.overrideWith((ref) => Stream.value(online)),
      tokenStoreProvider.overrideWithValue(tokens ?? MemoryTokenStore()),
      clinicSelectionStoreProvider.overrideWithValue(selection ?? MemoryClinicSelectionStore(clinicId: FakeClinicStore.mainClinicId)),
      ...extra,
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// What `main` does before the first frame, then the app.
Future<void> startApp(WidgetTester tester, ProviderContainer container) async {
  await tester.binding.setSurfaceSize(const Size(430, 932));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  container.read(localeSettingProvider);
  await tester.runAsync(() => container.read(localeSettingProvider.notifier).loaded);
  await container.read(authControllerProvider.notifier).restore();
  await container.read(appLockProvider.notifier).init();
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const DentalConsentApp()));
}

/// Pumps until [finder] matches (fake time advances 200 ms per pump).
Future<void> waitFor(WidgetTester tester, Finder finder, {Duration timeout = const Duration(seconds: 30)}) async {
  for (var waited = Duration.zero; waited < timeout; waited += const Duration(milliseconds: 200)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (finder.evaluate().isNotEmpty) return;
  }
  final texts = find.byType(Text).evaluate().map((e) => (e.widget as Text).data).whereType<String>().take(12).join(' | ');
  throw TestFailure('Timed out waiting for $finder. On screen: $texts');
}

/// Types the credentials on the sign-in screen and submits.
Future<void> signIn(WidgetTester tester, String login, String password) async {
  await waitFor(tester, find.byKey(const Key('sign-in-submit')));
  await tester.enterText(find.byKey(const Key('sign-in-login')), login);
  await tester.enterText(find.byKey(const Key('sign-in-password')), password);
  await tester.pump();
  await tester.tap(find.byKey(const Key('sign-in-submit')));
  await tester.pump();
}

TextDirection directionOf(WidgetTester tester) => Directionality.of(tester.element(find.byType(Scaffold).last));
