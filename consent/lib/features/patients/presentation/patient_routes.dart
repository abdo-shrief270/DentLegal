import 'package:go_router/go_router.dart';

import '../domain/patient.dart';
import 'add_patient_page.dart';
import 'patient_page.dart';
import 'patient_search_page.dart';

/// The patient screens, under `/home/patients`.
abstract final class PatientRoutes {
  static const search = '/home/patients';
  static const add = '/home/patients/new';
  static String patient(String id) => '/home/patients/${Uri.encodeComponent(id)}';

  /// Search, then `new` (an optional [NewPatient] as `extra` pre-fills the form) and `:patientId`.
  static GoRoute route() => GoRoute(
    path: 'patients',
    builder: (_, _) => const PatientSearchPage(),
    routes: [
      GoRoute(
        path: 'new',
        builder: (_, state) => AddPatientPage(initial: state.extra is NewPatient ? state.extra! as NewPatient : const NewPatient(fullName: '')),
      ),
      GoRoute(
        path: ':patientId',
        builder: (_, state) => PatientPage(patientId: state.pathParameters['patientId']!),
      ),
    ],
  );
}
