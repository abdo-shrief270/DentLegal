import 'package:dl_core/connectivity/offline_banner.dart';
import 'package:dl_core/security/idle_sign_out.dart';
import 'package:dl_core/security/lock_gate.dart';
import 'package:dl_core/settings/theme_setting.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/web_frame.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/router/app_router.dart';
import 'core/settings/locale_setting.dart';
import 'core/theme/consent_theme.dart';
import 'l10n/app_localizations.dart';

class DentalConsentApp extends ConsumerStatefulWidget {
  const DentalConsentApp({super.key});

  @override
  ConsumerState<DentalConsentApp> createState() => _DentalConsentAppState();
}

class _DentalConsentAppState extends ConsumerState<DentalConsentApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // «حسب الجهاز» follows the phone switching between light and dark.
  @override
  void didChangePlatformBrightness() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(themeSettingProvider);
    final brightness = switch (mode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => WidgetsBinding.instance.platformDispatcher.platformBrightness,
    };
    // The palette is set before the theme is built; the key below rebuilds every screen with it.
    AppColors.use(brightness);
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      debugShowCheckedModeBanner: false,
      theme: buildConsentTheme(brightness),
      themeAnimationDuration: Duration.zero,
      // Arabic by default; the layout direction follows the locale (right to left for Arabic).
      locale: ref.watch(localeSettingProvider),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      routerConfig: ref.watch(appRouterProvider),
      // Biometric lock over the whole app, and in the browser a sign-out after 30 idle minutes instead; a notice while
      // offline; in a wide browser window, a centred phone-width column.
      builder: (context, child) => KeyedSubtree(
        key: ValueKey(brightness),
        child: WebFrame(
          child: IdleSignOut(
            child: LockGate(child: OfflineBanner(child: child ?? const SizedBox.shrink())),
          ),
        ),
      ),
    );
  }
}
