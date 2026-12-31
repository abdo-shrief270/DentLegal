import 'package:dl_core/session/app_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_controller.dart';

/// DentLegal's sign-in state as dl_core sees it (the biometric lock and the idle sign-out): the [AuthController].
class AuthSession implements AppSession {
  AuthSession(this._ref);

  final Ref _ref;

  @override
  bool get isSignedIn => _ref.read(authControllerProvider) != null;

  @override
  Future<void> signOut() => _ref.read(authControllerProvider.notifier).logout();
}
