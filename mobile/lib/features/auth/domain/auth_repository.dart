import 'auth_models.dart';

/// Invite-only sign-in with a password (decided 6 Dec 2026: no SMS or email provider). The admin gives each dentist
/// an activation code; the dentist sets a password with it, then signs in with phone or email + password.
abstract interface class AuthRepository {
  /// Phone number (any format) or email + password. Throws [AuthException] `invalid_credentials` otherwise.
  Future<Session> login(String login, String password);

  /// Phone number + the admin's activation code + a new password: the first sign-in, or a new password after a
  /// forgotten one (other devices are signed out). Throws [AuthException] `activation_invalid` for a wrong code.
  Future<Session> activate(String phone, String code, String password);
  Future<Session> completeProfile(DentistProfile profile, {required bool acceptedTerms, required bool acceptedAiProcessing});
  Future<void> logout();
  Future<void> requestAccountDeletion();

  /// The saved session at app start (a stored token that still works), or null.
  Future<Session?> restore();
}

class AuthException implements Exception {
  const AuthException(this.code, this.message);
  final String code;
  final String message;

  @override
  String toString() => message;
}
