import 'package:dl_core/connectivity/offline_banner.dart';
import 'package:dl_core/security/idle_sign_out.dart';
import 'package:dl_core/security/lock_gate.dart';
import 'package:dl_core/settings/theme_setting.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/theme/app_theme.dart';
import 'package:dl_core/widgets/web_frame.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/router/app_router.dart';

class DentLegalApp extends ConsumerStatefulWidget {
  const DentLegalApp({super.key});

  @override
  ConsumerState<DentLegalApp> createState() => _DentLegalAppState();
}

class _DentLegalAppState extends ConsumerState<DentLegalApp> with WidgetsBindingObserver {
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
      title: 'DentLegal',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(brightness),
      // The palette switches at once; a cross-fade of the theme alone would mix the two for a moment.
      themeAnimationDuration: Duration.zero,
      // Arabic only in Project 1; the locale makes the whole app right-to-left.
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(appRouterProvider),
      // Biometric lock over the whole app (S5.4), and in the browser a sign-out after 30 idle minutes instead; a notice
      // while offline; in a wide browser window, a centred phone-width column.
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
