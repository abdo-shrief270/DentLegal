import 'package:dl_core/api/api_client.dart';

import '../domain/customization_models.dart';

/// docs/dental-consent-api.md §10. The clinic and doctor headers are added centrally by the API client.
class HttpCustomizationRepository implements CustomizationRepository {
  const HttpCustomizationRepository(this._api);

  final ApiClient _api;

  static String _base(String consentId) => '/dc/consents/${Uri.encodeComponent(consentId)}/customizations';

  @override
  Future<List<CustomizationRevision>> revisions(String consentId) async {
    final body = await _api.getPage(_base(consentId));
    return [
      for (final r in (body['data'] as List?) ?? const [])
        if (r is Map) CustomizationRevision.fromJson(r.cast<String, dynamic>()),
    ];
  }

  @override
  Future<CustomizationResult> save(
    String consentId, {
    required int baseRevisionNo,
    CustomizationMode mode = CustomizationMode.savedVersion,
    required List<ContentChange> changes,
  }) async => CustomizationResult.fromJson(
    await _api.post<Json>(
      _base(consentId),
      body: {
        'base_revision_no': baseRevisionNo,
        'mode': mode.code,
        'changes': [for (final c in changes) c.toJson()],
      },
    ),
  );

  @override
  Future<CustomizationDiff> diff(String consentId, {int? from, int? to}) async =>
      CustomizationDiff.fromJson(await _api.get<Json>('${_base(consentId)}/diff', query: {'from': ?from, 'to': ?to}));

  @override
  Future<CustomizationResult> reset(String consentId, {int? baseRevisionNo}) async =>
      CustomizationResult.fromJson(await _api.post<Json>('${_base(consentId)}/reset', body: {'base_revision_no': ?baseRevisionNo}));

  @override
  Future<String> submitForReview(String consentId, {required List<String> blockKeys, String? note}) async {
    final data = await _api.post<Json>(
      '${_base(consentId)}/submit-for-review',
      body: {'block_keys': blockKeys, 'note': note == null || note.trim().isEmpty ? null : note.trim()},
    );
    return data['proposal_id'] as String? ?? '';
  }
}
