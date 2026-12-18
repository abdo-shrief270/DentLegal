import 'package:freezed_annotation/freezed_annotation.dart';

part 'auth_models.freezed.dart';

/// The doctor's DentLegal profile, read from `GET /me` (completed in the DentLegal app, never here).
@freezed
abstract class DoctorProfile with _$DoctorProfile {
  const factory DoctorProfile({required String name, required String specialty, required String city, required String facility, String? licenseNo}) =
      _DoctorProfile;
}

/// The signed-in DentLegal account, as the DentLegal app maps it.
@freezed
abstract class Session with _$Session {
  const factory Session({required String phone, DoctorProfile? profile}) = _Session;

  const Session._();

  /// The account has not finished its first-time set-up in DentLegal (activation and profile).
  bool get needsProfile => profile == null;

  /// The doctor's name, or the phone number while there is no profile.
  String get displayName => profile?.name ?? phone;
}
