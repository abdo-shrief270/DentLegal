import 'auth_models.dart';

/// Sign-in with the DentLegal account (same users, same endpoints). Accounts are activated and their profile is
/// completed in the DentLegal app; this app only signs in, restores and signs out.
abstract interface class AuthRepository {
  /// Phone number (any format) or email + password. Throws [AuthException]: [AuthException.invalidCredentials], or
  /// [AuthException.accountNotActive] for an account that has not finished its set-up in DentLegal.
  Future<Session> login(String login, String password);

  Future<void> logout();

  /// The saved session at app start (a stored token that still works), or null.
  Future<Session?> restore();
}

/// A sign-in failure. The screens show a localised text for [code]; the server's own message is Arabic only.
class AuthException implements Exception {
  const AuthException(this.code);

  final String code;

  static const invalidCredentials = 'invalid_credentials';
  static const accountNotActive = 'account_not_active';

  @override
  String toString() => 'AuthException($code)';
}
