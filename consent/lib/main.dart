import 'package:dl_core/monitoring/error_tracking.dart';
import 'package:dl_core/security/app_lock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screen_protector/screen_protector.dart';

import 'app.dart';
import 'app_overrides.dart';
import 'core/settings/locale_setting.dart';
import 'features/auth/presentation/auth_controller.dart';

Future<void> main() => runWithErrorTracking(_start);

Future<void> _start() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer(overrides: consentOverrides);
  // The saved language before the first frame, so the app doesn't open in Arabic and then flip.
  container.read(localeSettingProvider);
  await container.read(localeSettingProvider.notifier).loaded;
  // Restore a signed-in session before the first frame, so the router starts on the right screen.
  await container.read(authControllerProvider.notifier).restore();
  // Cold start of a signed-in app: locked until the device biometrics pass (staff app lock, not part of any consent).
  await container.read(appLockProvider.notifier).init();
  // iOS: blur the app-switcher snapshot.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) await ScreenProtector.protectDataLeakageWithBlur();
  runApp(UncontrolledProviderScope(container: container, child: const DentalConsentApp()));
}
