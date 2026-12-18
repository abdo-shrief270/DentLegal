import 'package:dl_core/session/app_session.dart';

/// A signed-in (or not) app session that counts sign-outs.
class FakeSession implements AppSession {
  FakeSession({this._signedIn = true});

  bool _signedIn;
  int signOuts = 0;

  @override
  bool get isSignedIn => _signedIn;

  @override
  Future<void> signOut() async {
    signOuts++;
    _signedIn = false;
  }
}
