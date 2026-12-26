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

/// The signed-in dentist, or null. The token lives in secure storage (Keychain/Keystore), never in state.
@Riverpod(keepAlive: true)
class AuthController extends _$AuthController {
  @override
  Session? build() {
    // A 401 anywhere (expired token, account disabled by an admin) returns the app to sign-in.
    final api = ref.read(apiClientProvider)
      ..onUnauthorized = () {
        if (ref.mounted) state = null;
      };
    // A new NDA version published mid-session: the next API call answers `nda_required` and the router moves to the
    // NDA page.
    api.onApiError = (error) {
      if (error.code == 'nda_required') ndaRequired();
    };
    return null;
  }

  /// Holds the app on the NDA page (router) until [ndaAccepted].
  void ndaRequired() {
    final session = state;
    if (ref.mounted && session != null && !session.needsNda) state = session.copyWith(needsNda: true);
  }

  void ndaAccepted() {
    final session = state;
    if (session != null && session.needsNda) state = session.copyWith(needsNda: false);
  }

  /// At app start, before the first frame: reuse a stored token if it still works.
  Future<void> restore() async {
    state = await _repo.restore();
  }

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  Future<void> login(String login, String password) async {
    state = await _repo.login(login, password);
  }

  Future<void> activate(String phone, String code, String password) async {
    state = await _repo.activate(phone, code, password);
  }

  Future<void> completeProfile(DentistProfile profile, {required bool acceptedTerms, required bool acceptedAiProcessing}) async {
    state = await _repo.completeProfile(profile, acceptedTerms: acceptedTerms, acceptedAiProcessing: acceptedAiProcessing);
  }

  Future<void> logout() async {
    await _repo.logout();
    state = null;
  }

  Future<void> deleteAccount() async {
    await _repo.requestAccountDeletion();
    state = null;
  }
}
