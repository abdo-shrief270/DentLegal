import 'package:freezed_annotation/freezed_annotation.dart';

part 'auth_models.freezed.dart';

/// The doctor's DentLegal profile, read from `GET /me` (completed in the DentLegal app, never here).
@freezed
abstract class DoctorProfile with _$DoctorProfile {
  const factory DoctorProfile({required String name, required String specialty, required String city, required String facility, String? licenseNo}) =
      _DoctorProfile;
}

/// Who is signed in: a doctor (a DentLegal `dentist` account) or a clinic employee (`clinic_staff`, activated with a
/// clinic's access code; contract §2).
enum SessionRole { dentist, clinicStaff }

/// The signed-in account, as the DentLegal app maps it, plus the role.
@freezed
abstract class Session with _$Session {
  const factory Session({required String phone, DoctorProfile? profile, @Default(SessionRole.dentist) SessionRole role, String? name}) = _Session;

  const Session._();

  bool get isStaff => role == SessionRole.clinicStaff;

  /// A doctor's account has not finished its first-time set-up in DentLegal (activation and profile). Employees have
  /// no DentLegal profile.
  bool get needsProfile => !isStaff && profile == null;

  /// The doctor's name (or the employee's), or the phone number while there is none.
  String get displayName => profile?.name ?? name ?? phone;
}
