import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../features/auth/domain/auth_models.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/auth/presentation/sign_in_page.dart';
import '../../features/clinics/presentation/clinic_providers.dart';
import '../../features/clinics/presentation/clinic_routes.dart';
import '../../features/consents/presentation/consent_routes.dart';
import '../../features/staff/presentation/staff_activation_page.dart';
import '../../features/entitlement/presentation/checking_page.dart';
import '../../features/entitlement/presentation/entitlement_gate_page.dart';
import '../../features/entitlement/presentation/entitlement_providers.dart';
import '../../features/home/presentation/app_shell.dart';
import '../../features/home/presentation/coming_soon_page.dart';
import '../../features/home/presentation/home_page.dart';
import '../../features/home/presentation/sections.dart';
import '../../features/library/presentation/library_routes.dart';
import '../../features/patients/presentation/patient_routes.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../features/signing/presentation/signing_routes.dart';
import '../../features/wizard/presentation/wizard_routes.dart';

part 'app_router.g.dart';

abstract final class Routes {
  static const signIn = '/sign-in';
  static const checking = '/checking';
  static const gate = '/subscription';
  static const home = '/home';
  static const settings = '/settings';

  /// After the entitlement check: load the clinics, then create the first one or choose (ClinicGatePage).
  static const clinicGate = ClinicLocations.gate;

  /// Public: an employee's first sign-in with the clinic's access code.
  static const staffActivate = '/staff-activate';
}

/// Pure redirect rules, unit-tested in test/router_redirect_test.dart: signed out → sign-in (or the employee
/// activation); signed in → the entitlement check, then the gate (not entitled, or the check failed), then the clinic
/// (create the first one, or choose), then the app.
@visibleForTesting
String? redirectFor(Session? session, EntitlementStatus entitlement, String path, {ClinicGate clinic = ClinicGate.ready}) {
  if (session == null) return path == Routes.signIn || path == Routes.staffActivate ? null : Routes.signIn;
  switch (entitlement) {
    case EntitlementStatus.checking:
      // A retry from the gate keeps the gate on screen (its button shows the progress).
      return path == Routes.checking || path == Routes.gate ? null : Routes.checking;
    case EntitlementStatus.denied || EntitlementStatus.failed:
      return path == Routes.gate ? null : Routes.gate;
    case EntitlementStatus.entitled:
      if (clinic != ClinicGate.ready) return path == Routes.clinicGate ? null : Routes.clinicGate;
      return const {Routes.signIn, Routes.checking, Routes.gate, Routes.staffActivate, Routes.clinicGate, '/'}.contains(path) ? Routes.home : null;
  }
}

@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  (Session?, EntitlementStatus, ClinicGate) read() =>
      (ref.read(authControllerProvider), entitlementStatusOf(ref.read(entitlementProvider)), ref.read(clinicGateProvider));
  final gate = ValueNotifier(read());
  ref
    ..listen(authControllerProvider, (_, _) => gate.value = read())
    ..listen(entitlementProvider, (_, _) => gate.value = read())
    ..listen(clinicGateProvider, (_, _) => gate.value = read())
    ..onDispose(gate.dispose);

  return GoRouter(
    initialLocation: Routes.signIn,
    refreshListenable: gate,
    redirect: (context, state) => redirectFor(gate.value.$1, gate.value.$2, state.uri.path, clinic: gate.value.$3),
    routes: [
      GoRoute(path: Routes.signIn, builder: (_, _) => const SignInPage()),
      GoRoute(path: Routes.checking, builder: (_, _) => const CheckingPage()),
      GoRoute(path: Routes.gate, builder: (_, _) => const EntitlementGatePage()),
      // The signed-in screens, in the frame that adds the navigation rail on wide screens (C9.3).
      ShellRoute(
        builder: (_, state, child) => AppShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: Routes.home,
            builder: (_, _) => const HomePage(),
            routes: [
              PatientRoutes.route(),
              LibraryRoutes.route(),
              WizardRoutes.route(),
              ConsentRoutes.route(),
              for (final section in HomeSection.values)
                if (!section.built)
                  GoRoute(
                    path: section.path,
                    builder: (_, _) => ComingSoonPage(section: section),
                  ),
            ],
          ),
          GoRoute(path: Routes.settings, builder: (_, _) => const SettingsPage()),
        ],
      ),
      SigningRoutes.route(),
      GoRoute(path: Routes.staffActivate, builder: (_, _) => const StaffActivationPage()),
      ...clinicRoutes,
    ],
  );
}
