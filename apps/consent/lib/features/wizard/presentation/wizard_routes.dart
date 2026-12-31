import 'package:go_router/go_router.dart';

import '../../patients/presentation/add_patient_page.dart';
import 'wizard_page.dart';

/// «إقرار جديد», under `/home/new-consent`; `?patient_id=` starts with that patient chosen (from the patient page).
abstract final class WizardRoutes {
  static const start = '/home/new-consent';
  static String forPatient(String patientId) => '$start?patient_id=${Uri.encodeQueryComponent(patientId)}';

  /// «إقرار مُصحّح» of a signed consent (§12.3): the wizard prefilled from it.
  static String correction(String consentId) => '$start?correction_of=${Uri.encodeQueryComponent(consentId)}';

  /// Adding a patient from the wizard: the add-patient screen, which hands back `(patientId, idDocumentChecked)` instead
  /// of opening the patient.
  static const addPatient = '/home/new-consent/patient';

  static GoRoute route() => GoRoute(
    path: 'new-consent',
    builder: (_, state) => NewConsentWizardPage(patientId: state.uri.queryParameters['patient_id'], correctionOf: state.uri.queryParameters['correction_of']),
    routes: [
      GoRoute(
        path: 'patient',
        builder: (context, state) => AddPatientPage(onPicked: (patientId, idChecked) => GoRouter.of(context).pop((patientId, idChecked))),
      ),
    ],
  );
}
