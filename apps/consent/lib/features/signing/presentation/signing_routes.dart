import 'package:go_router/go_router.dart';

import 'patient_mode_page.dart';

/// Patient mode is a top-level route: nothing of the app sits under it, so there is nothing to go back to.
abstract final class SigningRoutes {
  static const patientModePrefix = '/patient-mode';
  static String patientMode(String consentId) => '$patientModePrefix/${Uri.encodeComponent(consentId)}';

  static bool isPatientMode(String path) => path.startsWith('$patientModePrefix/');

  static GoRoute route() => GoRoute(
    path: '$patientModePrefix/:consentId',
    builder: (_, state) => PatientModePage(consentId: state.pathParameters['consentId']!),
  );
}
