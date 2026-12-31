import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';

import '../domain/entitlement.dart';

/// `GET /dc/entitlement` → `{"data": {"entitled": bool, "reason": string|null}}`.
class HttpEntitlementRepository implements EntitlementRepository {
  const HttpEntitlementRepository(this._api);

  final ApiClient _api;

  @override
  Future<Entitlement> check() async {
    try {
      return Entitlement.fromJson(await _api.get<Json>('/dc/entitlement'));
    } on ApiError catch (e) {
      // The `dc.entitled` middleware's refusal is an answer, not a failed check.
      if (e.code == 'entitlement_required') return const Entitlement(entitled: false, reason: 'entitlement_required');
      rethrow;
    }
  }
}
