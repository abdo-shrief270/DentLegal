import 'package:freezed_annotation/freezed_annotation.dart';

import 'mobile.dart';

part 'patient.freezed.dart';

/// Whose number `mobile` is (docs/dental-consent-api.md §9.2): the patient's, or the guardian's for a minor or a
/// patient without a phone.
enum MobileOwner {
  patient,
  guardian;

  static MobileOwner parse(Object? v) => v == 'guardian' ? guardian : patient;
}

/// «الجنس / Sex» of the client's paper consent form (docs/dental-consent-api.md §4): optional, typed by staff, never
/// read from the examination sheet. The API spells it `male` / `female`.
enum PatientSex {
  male,
  female;

  /// The API's value; null (or anything else) is not recorded.
  static PatientSex? parse(Object? v) => switch (v) {
    'male' => male,
    'female' => female,
    _ => null,
  };
}

/// A patient of the acting doctor in the selected clinic (docs/dental-consent-api.md §4, §9.2). The API returns the
/// national ID and the mobile as their last four digits (the patient's own page gets the mobile masked, `05• •••
/// 4417`); the file number in full; the age only when it was written on the sheet or typed, never computed.
@freezed
abstract class Patient with _$Patient {
  const factory Patient({
    required String id,
    required String fullName,
    String? nationalIdLast4,
    String? fileNo,
    String? mobileLast4,

    /// `mobile_masked`, which only `GET /dc/patients/{id}` returns; null in lists.
    String? mobileMasked,
    @Default(MobileOwner.patient) MobileOwner mobileOwner,
    int? age,

    /// Null when not recorded.
    PatientSex? sex,
    @Default(0) int consentsCount,
    DateTime? createdAt,
  }) = _Patient;

  const Patient._();

  /// `{"id", "full_name", "identifiers": [{"type": "national_id", "last4"}, {"type": "medical_file_no", "value"}],
  /// "mobile_last4", "mobile_owner", "age", "sex", "mobile_masked" (the patient's own page only), "consents_count",
  /// "created_at"}`. The mobile is never among the identifiers; unknown identifier types are ignored.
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
    final masked = json['mobile_masked'];
    final age = json['age'];
    return Patient(
      id: json['id'] as String,
      fullName: json['full_name'] as String? ?? '',
      nationalIdLast4: last4,
      fileNo: fileNo,
      mobileLast4: json['mobile_last4'] as String?,
      mobileMasked: masked is String && masked.trim().isNotEmpty ? masked.trim() : null,
      mobileOwner: MobileOwner.parse(json['mobile_owner']),
      age: age is num ? age.toInt() : int.tryParse('${age ?? ''}'),
      sex: PatientSex.parse(json['sex']),
      consentsCount: (json['consents_count'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '')?.toUtc(),
    );
  }

  /// `•••• 1234`, or null without a national ID.
  String? get maskedNationalId => nationalIdLast4 == null ? null : '•••• $nationalIdLast4';

  /// `05• ••• 4417`, or null without a mobile.
  String? get maskedMobile => mobileMasked ?? (mobileLast4 == null ? null : SaudiMobile.masked(mobileLast4!));

  bool get isMinor => age != null && age! < NewPatient.adultAge;
}

/// What `POST /dc/patients/match` found for the details being entered (plan §7, duplicate control; §9.2: patients
/// with the same mobile, which is not unique, as families may share one).
@freezed
abstract class PatientMatch with _$PatientMatch {
  const factory PatientMatch({
    Patient? nationalIdMatch,
    Patient? fileNoMatch,
    @Default(<Patient>[]) List<Patient> mobileMatches,
    @Default(<Patient>[]) List<Patient> nameMatches,
  }) = _PatientMatch;

  const PatientMatch._();

  static List<Patient> _list(Object? v) => [
    for (final p in (v as List?) ?? const [])
      if (p is Map) Patient.fromJson(p.cast<String, dynamic>()),
  ];

  static PatientMatch fromJson(Map<String, dynamic> json) => PatientMatch(
    nationalIdMatch: json['national_id_match'] is Map ? Patient.fromJson((json['national_id_match'] as Map).cast<String, dynamic>()) : null,
    fileNoMatch: json['file_no_match'] is Map ? Patient.fromJson((json['file_no_match'] as Map).cast<String, dynamic>()) : null,
    mobileMatches: _list(json['mobile_matches']),
    nameMatches: _list(json['name_matches']),
  );

  bool get isEmpty => nationalIdMatch == null && fileNoMatch == null && mobileMatches.isEmpty && nameMatches.isEmpty;
}

/// The identity fields of a new patient, already normalised (Latin digits, trimmed; the mobile as `+9665XXXXXXXX`;
/// empty optional fields are null). The same five fields the examination-sheet reading fills (§9.3). The form
/// requires the name, the national ID and the mobile; [nationalId] and [mobile] are nullable only so a form can
/// start empty.
@freezed
abstract class NewPatient with _$NewPatient {
  const factory NewPatient({
    required String fullName,
    String? nationalId,
    String? mobile,
    @Default(MobileOwner.patient) MobileOwner mobileOwner,
    int? age,

    /// «الجنس / Sex»: optional, never read from the sheet.
    PatientSex? sex,
    String? fileNo,

    /// «تم التحقق من وثيقة الهوية»: staff looked at the identity document. Sent on create only; never described as a
    /// government identity check.
    @Default(false) bool idDocumentChecked,
  }) = _NewPatient;

  const NewPatient._();

  /// Under this age the patient is a minor, and the number is the guardian's by default.
  static const adultAge = 18;
  static const maxAge = 120;

  bool get isMinor => age != null && age! < adultAge;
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

/// A kept examination sheet of a patient (§9.4): when it was confirmed and a signed link to the image, valid for five
/// minutes (a `fake:` link in fake mode, drawn on the device).
class ExamSheet {
  const ExamSheet({required this.id, required this.url, this.createdAt});

  final String id;
  final String url;
  final DateTime? createdAt;

  static ExamSheet fromJson(Map<String, dynamic> j) =>
      ExamSheet(id: j['id'] as String? ?? '', url: j['url'] as String? ?? '', createdAt: DateTime.tryParse(j['created_at'] as String? ?? '')?.toUtc());

  bool get isFake => url.startsWith('fake:');
}

abstract interface class PatientRepository {
  /// `GET /dc/patients/search?q=&age=`, the first page. [query] is already normalised (see `patient_query.dart`);
  /// [age] is an exact filter applied inside every tier (§9.2).
  Future<List<Patient>> search(String query, {int? age});

  /// `GET /dc/patients/{patient}/exam-sheets` (§9.4), newest first. Each listed link is audited on the server.
  Future<List<ExamSheet>> examSheets(String patientId);

  /// `GET /dc/patients/{id}`.
  Future<Patient> get(String id);

  /// `POST /dc/patients/match`. Read-only.
  Future<PatientMatch> match(NewPatient patient);

  /// `POST /dc/patients`. Throws [PatientConflict] on a 409.
  Future<Patient> create(NewPatient patient, {bool confirmFileNoDuplicate = false});
}
