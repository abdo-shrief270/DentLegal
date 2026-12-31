import 'package:go_router/go_router.dart';

import '../../staff/presentation/grants_page.dart';
import 'branding_page.dart';
import 'clinic_details_page.dart';
import 'clinic_gate_page.dart';
import 'members_page.dart';

/// The clinic screens' locations.
abstract final class ClinicLocations {
  static const gate = '/clinic';
  static const create = '/clinics/new';

  static String details(String clinicId) => '/clinics/${Uri.encodeComponent(clinicId)}';
  static String branding(String clinicId) => '${details(clinicId)}/branding';
  static String members(String clinicId) => '${details(clinicId)}/members';
  static String grants(String clinicId) => '${details(clinicId)}/grants';
}

/// Added to the app router in one line, so the clinic feature keeps its routes here.
final clinicRoutes = <RouteBase>[
  GoRoute(path: ClinicLocations.gate, builder: (_, _) => const ClinicGatePage()),
  // Before `:clinicId`, which would match «new» too.
  GoRoute(path: ClinicLocations.create, builder: (_, _) => const CreateClinicPage()),
  GoRoute(
    path: '/clinics/:clinicId',
    builder: (_, s) => ClinicDetailsPage(clinicId: s.pathParameters['clinicId']!),
    routes: [
      GoRoute(
        path: 'branding',
        builder: (_, s) => BrandingPage(clinicId: s.pathParameters['clinicId']!),
      ),
      GoRoute(
        path: 'members',
        builder: (_, s) => MembersPage(clinicId: s.pathParameters['clinicId']!),
      ),
      GoRoute(
        path: 'grants',
        builder: (_, s) => GrantsPage(clinicId: s.pathParameters['clinicId']!),
      ),
    ],
  ),
];
