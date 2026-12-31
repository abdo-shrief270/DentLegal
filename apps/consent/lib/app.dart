import 'package:dl_core/connectivity/offline_banner.dart';
import 'package:dl_core/security/idle_sign_out.dart';
import 'package:dl_core/security/lock_gate.dart';
import 'package:dl_core/settings/theme_setting.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/web_frame.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/router/app_router.dart';
import 'core/settings/locale_setting.dart';
import 'core/widgets/adaptive_layout.dart';
import 'core/theme/consent_theme.dart';
import 'features/signing/presentation/signing_routes.dart';
import 'l10n/app_localizations.dart';

class DentalConsentApp extends ConsumerStatefulWidget {
  const DentalConsentApp({super.key});

  @override
  ConsumerState<DentalConsentApp> createState() => _DentalConsentAppState();
}

class _DentalConsentAppState extends ConsumerState<DentalConsentApp> with WidgetsBindingObserver {
  /// Keeps the app's state when patient mode drops the browser's phone-width frame.
  final _content = GlobalKey();

  GoRouter? _router;
  bool _patientMode = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _router?.routerDelegate.removeListener(_routeChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The router notifies while it builds; the frame follows patient mode just after.
  void _routeChanged() {
    final patientMode = SigningRoutes.isPatientMode(_router!.routerDelegate.currentConfiguration.uri.path);
    if (patientMode == _patientMode) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _patientMode = patientMode);
    });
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
    final router = ref.watch(appRouterProvider);
    if (!identical(router, _router)) {
      _router?.routerDelegate.removeListener(_routeChanged);
      _router = router..routerDelegate.addListener(_routeChanged);
    }
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      debugShowCheckedModeBanner: false,
      theme: buildConsentTheme(brightness),
      themeAnimationDuration: Duration.zero,
      // Arabic by default; the layout direction follows the locale (right to left for Arabic).
      locale: ref.watch(localeSettingProvider),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      routerConfig: router,
      // Biometric lock over the whole app, and in the browser a sign-out after 30 idle minutes instead; a notice while
      // offline; in a browser window between a phone's and a tablet's width, a centred phone-width column, except in
      // patient mode, which uses the whole screen (a tablet in landscape puts the text and the signature side by side).
      // From AppLayout.wide the window is the app's again: the rail and two-pane layouts take it (C9.3).
      builder: (context, child) => KeyedSubtree(
        key: ValueKey(brightness),
        child: Builder(
          builder: (context) {
            final content = KeyedSubtree(
              key: _content,
              child: IdleSignOut(
                child: LockGate(child: OfflineBanner(child: child ?? const SizedBox.shrink())),
              ),
            );
            return _patientMode ? content : WebFrame(fullWindowFrom: AppLayout.wide, child: content);
          },
        ),
      ),
    );
  }
}
