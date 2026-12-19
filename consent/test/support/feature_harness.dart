import 'package:dental_consent/core/theme/consent_theme.dart';
import 'package:dental_consent/features/library/presentation/library_routes.dart';
import 'package:dental_consent/features/patients/presentation/patient_routes.dart';
import 'package:dental_consent/l10n/app_localizations.dart';
import 'package:dl_core/connectivity/connectivity.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Phone and tablet surfaces for the layout tests.
const phoneSize = Size(390, 844);
const tabletSize = Size(1024, 768);

/// The patient and library screens alone (no sign-in), opened at [location], in [locale], on a [size] surface.
/// Returns the router, to read where the app went.
Future<GoRouter> pumpFeature(
  WidgetTester tester, {
  required String location,
  List<Override> overrides = const [],
  Locale locale = const Locale('ar'),
  Size size = phoneSize,
  bool online = true,
  Object? extra,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  AppColors.use(Brightness.light);
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder: (_, _) => const Scaffold(body: Text('home')),
        routes: [PatientRoutes.route(), LibraryRoutes.route()],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [onlineProvider.overrideWith((ref) => Stream.value(online)), ...overrides],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: buildConsentTheme(Brightness.light),
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        routerConfig: router,
      ),
    ),
  );
  router.push(location, extra: extra);
  await tester.pump();
  await tester.pump();
  return router;
}

/// Pumps in 100 ms steps until [finder] matches.
Future<void> pumpUntil(WidgetTester tester, Finder finder, {Duration timeout = const Duration(seconds: 10)}) async {
  for (var waited = Duration.zero; waited < timeout; waited += const Duration(milliseconds: 100)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  final texts = find.byType(Text).evaluate().map((e) => (e.widget as Text).data).whereType<String>().take(15).join(' | ');
  throw TestFailure('Timed out waiting for $finder. On screen: $texts');
}
