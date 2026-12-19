import '../../auth/domain/auth_models.dart';

/// An employee's first sign-in with the one-time access code from their clinic (docs/dental-consent-api.md §2):
/// sets their password and returns a signed-in `clinic_staff` session. Throws `ApiError` (`access_code_invalid`,
/// `validation_failed`, `rate_limited`, network errors).
abstract interface class StaffActivationRepository {
  Future<Session> activate({required String phone, required String accessCode, required String password});
}

/// The API's password rule for an employee (StaffActivationController): at least 10 characters, with letters and
/// numbers.
abstract final class StaffPasswordRule {
  static const minLength = 10;

  static bool ok(String v) => v.length >= minLength && RegExp(r'\p{L}', unicode: true).hasMatch(v) && RegExp(r'\d').hasMatch(v);
}
