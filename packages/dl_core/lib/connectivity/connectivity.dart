import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'connectivity.g.dart';

/// Whether the phone has any network (Wi-Fi, mobile data, ethernet, VPN). Having one does not prove the API is
/// reachable; a weak network still shows up as request errors, which the screens retry. Starts as online, and stays
/// online where the platform cannot tell (tests, some browsers).
@Riverpod(keepAlive: true)
Stream<bool> online(Ref ref) async* {
  final connectivity = Connectivity();
  bool isOnline(List<ConnectivityResult> r) => r.any((c) => c != ConnectivityResult.none);
  yield true;
  try {
    yield isOnline(await connectivity.checkConnectivity());
    yield* connectivity.onConnectivityChanged.map(isOnline);
  } on Object {
    // No connectivity plugin here: assume online.
  }
}
