import 'package:dl_core/fake/fake_latency.dart';

import '../domain/entitlement.dart';

/// Fake mode: every signed-in doctor is entitled, like the back end's adapter today (plan decision K2).
class FakeEntitlementRepository implements EntitlementRepository {
  const FakeEntitlementRepository();

  @override
  Future<Entitlement> check() async {
    await fakeLatency(250);
    return const Entitlement(entitled: true);
  }
}
