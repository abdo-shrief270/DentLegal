import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_session.g.dart';

/// The app's sign-in state as the core needs it (the biometric lock and the idle sign-out). dl_core knows no app
/// feature, so each app implements this over its own auth controller and overrides [appSessionProvider].
abstract interface class AppSession {
  bool get isSignedIn;
  Future<void> signOut();
}

/// Must be overridden in the app's root container, e.g. `appSessionProvider.overrideWith(MyAuthSession.new)`.
@Riverpod(keepAlive: true)
AppSession appSession(Ref ref) => throw UnimplementedError('Override appSessionProvider with the app\'s AppSession.');
