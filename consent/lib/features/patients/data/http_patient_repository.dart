import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';

import '../domain/patient.dart';

/// docs/dental-consent-api.md §4. The clinic and doctor headers (`X-Clinic-Id`, `X-Doctor-Id`) are added centrally by
/// the API client, not here.
class HttpPatientRepository implements PatientRepository {
  const HttpPatientRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<Patient>> search(String query, {int? age}) async {
    final body = await _api.getPage('/dc/patients/search', query: {'q': query, 'age': ?age});
    return [
      for (final p in (body['data'] as List?) ?? const [])
        if (p is Map) Patient.fromJson(p.cast<String, dynamic>()),
    ];
  }

  @override
  Future<List<ExamSheet>> examSheets(String patientId) async {
    final body = await _api.getPage('/dc/patients/${Uri.encodeComponent(patientId)}/exam-sheets');
    return [
      for (final e in (body['data'] as List?) ?? const [])
        if (e is Map) ExamSheet.fromJson(e.cast<String, dynamic>()),
    ];
  }

  @override
  Future<Patient> get(String id) async => Patient.fromJson(await _api.get<Json>('/dc/patients/${Uri.encodeComponent(id)}'));

  @override
  Future<PatientMatch> match(NewPatient patient) async => PatientMatch.fromJson(await _api.post<Json>('/dc/patients/match', body: _fields(patient)));

  @override
  Future<Patient> create(NewPatient patient, {bool confirmFileNoDuplicate = false}) async {
    try {
      return Patient.fromJson(
        await _api.post<Json>(
          '/dc/patients',
          body: {
            ..._fields(patient),
            if (patient.sex != null) 'sex': patient.sex!.name,
            if (patient.idDocumentChecked) 'id_document_checked': true,
            if (confirmFileNoDuplicate) 'confirm_file_no_duplicate': true,
          },
        ),
      );
    } on ApiError catch (e) {
      if (e.status == 409 && (e.code == PatientConflict.duplicate || e.code == PatientConflict.fileNoExists)) {
        throw PatientConflict(e.code, e.details['patient_id'] as String?);
      }
      rethrow;
    }
  }

  /// Only the fields that have a value (§4, §9.2); `mobile_owner` whenever there is a mobile.
  static Map<String, Object> _fields(NewPatient p) => {
    'full_name': p.fullName,
    if (p.nationalId != null) 'national_id': p.nationalId!,
    if (p.mobile != null) ...{'mobile': p.mobile!, 'mobile_owner': p.mobileOwner.name},
    if (p.age != null) 'age': p.age!,
    if (p.fileNo != null) 'medical_file_no': p.fileNo!,
  };
}
