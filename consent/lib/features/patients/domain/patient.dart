import 'package:freezed_annotation/freezed_annotation.dart';

part 'patient.freezed.dart';

/// A patient of the acting doctor in the selected clinic (docs/dental-consent-api.md §4). The API returns the national
/// ID as its last four digits only; the file number in full.
@freezed
abstract class Patient with _$Patient {
  const factory Patient({
    required String id,
    required String fullName,
    String? nationalIdLast4,
    String? fileNo,
    @Default(0) int consentsCount,
    DateTime? createdAt,
  }) = _Patient;

  const Patient._();

  /// `{"id", "full_name", "identifiers": [{"type": "national_id", "last4"}, {"type": "medical_file_no", "value"}],
  /// "consents_count", "created_at"}`. Unknown identifier types are ignored.
  static Patient fromJson(Map<String, dynamic> json) {
    String? last4;
    String? fileNo;
    for (final id in (json['identifiers'] as List?) ?? const []) {
      if (id is! Map) continue;
      switch (id['type']) {
        case 'national_id':
          last4 = id['last4'] as String?;
        case 'medical_file_no':
          fileNo = id['value'] as String?;
      }
    }
    return Patient(
      id: json['id'] as String,
      fullName: json['full_name'] as String? ?? '',
      nationalIdLast4: last4,
      fileNo: fileNo,
      consentsCount: (json['consents_count'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '')?.toUtc(),
    );
  }

  /// `•••• 1234`, or null without a national ID.
  String? get maskedNationalId => nationalIdLast4 == null ? null : '•••• $nationalIdLast4';
}

/// What `POST /dc/patients/match` found for the details being entered (plan §7, duplicate control).
@freezed
abstract class PatientMatch with _$PatientMatch {
  const factory PatientMatch({Patient? nationalIdMatch, Patient? fileNoMatch, @Default(<Patient>[]) List<Patient> nameMatches}) = _PatientMatch;

  const PatientMatch._();

  static PatientMatch fromJson(Map<String, dynamic> json) => PatientMatch(
    nationalIdMatch: json['national_id_match'] is Map ? Patient.fromJson((json['national_id_match'] as Map).cast<String, dynamic>()) : null,
    fileNoMatch: json['file_no_match'] is Map ? Patient.fromJson((json['file_no_match'] as Map).cast<String, dynamic>()) : null,
    nameMatches: [
      for (final p in (json['name_matches'] as List?) ?? const [])
        if (p is Map) Patient.fromJson(p.cast<String, dynamic>()),
    ],
  );

  bool get isEmpty => nationalIdMatch == null && fileNoMatch == null && nameMatches.isEmpty;
}

/// The three identity fields of a new patient, already normalised (Latin digits, trimmed; empty optional fields are
/// null). The same three fields the examination-sheet reading will fill later.
@freezed
abstract class NewPatient with _$NewPatient {
  const factory NewPatient({required String fullName, String? nationalId, String? fileNo}) = _NewPatient;
}

/// A 409 from `POST /dc/patients`: the national ID ([duplicate], `patient_duplicate`) or the file number
/// ([fileNoExists], `patient_file_no_exists`) already belongs to [patientId].
class PatientConflict implements Exception {
  const PatientConflict(this.code, this.patientId);

  static const duplicate = 'patient_duplicate';
  static const fileNoExists = 'patient_file_no_exists';

  final String code;
  final String? patientId;

  bool get isNationalId => code == duplicate;

  @override
  String toString() => 'PatientConflict($code)';
}

abstract interface class PatientRepository {
  /// `GET /dc/patients/search?q=`, the first page. [query] is already normalised (see `patient_query.dart`).
  Future<List<Patient>> search(String query);

  /// `GET /dc/patients/{id}`.
  Future<Patient> get(String id);

  /// `POST /dc/patients/match`. Read-only.
  Future<PatientMatch> match(NewPatient patient);

  /// `POST /dc/patients`. Throws [PatientConflict] on a 409.
  Future<Patient> create(NewPatient patient, {bool confirmFileNoDuplicate = false});
}
