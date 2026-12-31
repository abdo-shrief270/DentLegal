import 'package:dl_core/api/api_client.dart';

import '../domain/credit_models.dart';
import '../domain/credits_repository.dart';

/// `GET /me/credits` and `GET /me/credits/history` (cursor-paginated, newest first).
class HttpCreditsRepository implements CreditsRepository {
  HttpCreditsRepository(this._api);

  final ApiClient _api;

  @override
  Future<CreditBalance> balance() async {
    // ApiClient.get already returns the response's `data`.
    final data = await _api.get<Json>('/me/credits');
    return CreditBalance.fromJson(data);
  }

  @override
  Future<CreditHistoryPage> history({String? cursor}) async {
    final res = await _api.getPage('/me/credits/history', query: {'cursor': ?cursor});
    final lines = [for (final row in res['data'] as List) CreditLine.fromJson((row as Map).cast<String, dynamic>())];
    return CreditHistoryPage(lines, (res['meta'] as Map?)?['next_cursor'] as String?);
  }
}
