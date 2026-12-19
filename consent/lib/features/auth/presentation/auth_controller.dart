import 'package:dl_core/api/api_config.dart';
import 'package:dl_core/api/api_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/fake_auth_repository.dart';
import '../data/http_auth_repository.dart';
import '../domain/auth_models.dart';
import '../domain/auth_repository.dart';

part 'auth_controller.g.dart';

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) =>
    ApiConfig.useRealApi ? HttpAuthRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)) : FakeAuthRepository();

/// The signed-in doctor (a DentLegal account), or null. The token lives in secure storage, never in state.
@Riverpod(keepAlive: true)
class AuthController extends _$AuthController {
  @override
  Session? build() {
    // A 401 anywhere (expired token, account disabled by an admin) returns the app to sign-in.
    ref.read(apiClientProvider).onUnauthorized = () {
      if (ref.mounted) state = null;
    };
    return null;
  }

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  /// At app start, before the first frame: reuse a stored token if it still works.
  Future<void> restore() async {
    state = await _repo.restore();
  }

  Future<void> login(String login, String password) async {
    state = await _repo.login(login, password);
  }

  /// A session started outside [login]: an employee's first sign-in with a clinic access code (the token is already
  /// stored by the activation call).
  void signedIn(Session session) => state = session;

  Future<void> logout() async {
    await _repo.logout();
    state = null;
  }
}
