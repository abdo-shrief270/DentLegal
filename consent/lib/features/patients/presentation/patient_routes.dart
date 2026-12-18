import 'package:dl_core/api/api_config.dart';
import 'package:go_router/go_router.dart';

import '../domain/patient.dart';
import 'add_patient_page.dart';
import 'patient_page.dart';
import 'patient_search_page.dart';
import 'widgets/patient_identity_form.dart';

/// The patient screens, under `/home/patients`.
abstract final class PatientRoutes {
  static const search = '/home/patients';
  static const add = '/home/patients/new';
  static String patient(String id) => '/home/patients/${Uri.encodeComponent(id)}';

  /// Fake-data builds only: `/home/patients/new?ocr_preview` opens the form as the examination-sheet reading will,
  /// pre-filled with [ocrPreview] (synthetic) and the national ID marked uncertain. A preview until that step exists.
  static const ocrPreviewParam = 'ocr_preview';
  static const ocrPreview = NewPatient(fullName: 'سلمى فهد العتيبي', nationalId: '1098765431', fileNo: 'F-30117');

  /// Search, then `new` (an optional [NewPatient] as `extra` pre-fills the form) and `:patientId`.
  static GoRoute route() => GoRoute(
    path: 'patients',
    builder: (_, _) => const PatientSearchPage(),
    routes: [
      GoRoute(
        path: 'new',
        builder: (_, state) {
          if (ApiConfig.mockData && state.uri.queryParameters.containsKey(ocrPreviewParam)) {
            return const AddPatientPage(initial: ocrPreview, uncertain: {PatientField.nationalId});
          }
          return AddPatientPage(initial: state.extra is NewPatient ? state.extra! as NewPatient : const NewPatient(fullName: ''));
        },
      ),
      GoRoute(
        path: ':patientId',
        builder: (_, state) => PatientPage(patientId: state.pathParameters['patientId']!),
      ),
    ],
  );
}
