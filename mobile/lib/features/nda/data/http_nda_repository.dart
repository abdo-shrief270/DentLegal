import 'package:dl_core/api/api_client.dart';

import '../domain/nda_models.dart';
import '../domain/nda_repository.dart';

class HttpNdaRepository implements NdaRepository {
  HttpNdaRepository(this._api, {this.platform});

  final ApiClient _api;

  /// `ios`, `android` or `web`; the server falls back to the signed-in device's platform.
  final String? platform;

  @override
  Future<NdaStatus> status() async => NdaStatus.fromJson(await _api.get<Json>('/nda'));

  @override
  Future<NdaAcceptance> accept(NdaDocument document) async {
    final data = await _api.post<Json>('/nda/accept', body: {'nda_version_id': document.id, 'content_sha256': document.sha256, 'platform': ?platform});
    return NdaAcceptance.fromJson(data);
  }
}
