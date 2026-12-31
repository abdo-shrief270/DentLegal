import 'package:dl_core/api/api_client.dart';

import '../domain/consent_models.dart';

/// docs/dental-consent-api.md §8 and the search of §12.4. The clinic and doctor headers are added centrally by the API client.
class HttpConsentRepository implements ConsentRepository {
  const HttpConsentRepository(this._api);

  final ApiClient _api;

  @override
  Future<Consent> create(NewConsent consent, {required String idempotencyKey}) async =>
      Consent.fromJson(await _api.post<Json>('/dc/consents', body: consent.toJson(), headers: {'Idempotency-Key': idempotencyKey}));

  @override
  Future<ConsentPage> list(ConsentQuery query, {String? cursor}) async {
    final body = await _api.getPage('/dc/consents', query: query.toParams(cursor: cursor));
    final meta = body['meta'];
    final next = meta is Map ? meta['next_cursor'] as String? : null;
    return ConsentPage(
      items: [
        for (final c in (body['data'] as List?) ?? const [])
          if (c is Map) ConsentSummary.fromJson(c.cast<String, dynamic>()),
      ],
      nextCursor: next == null || next.isEmpty ? null : next,
    );
  }

  @override
  Future<Consent> get(String id) async => Consent.fromJson(await _api.get<Json>('/dc/consents/${Uri.encodeComponent(id)}'));

  @override
  Future<List<ConsentSummary>> patientConsents(String patientId) async {
    final body = await _api.getPage('/dc/patients/${Uri.encodeComponent(patientId)}/consents');
    return [
      for (final c in (body['data'] as List?) ?? const [])
        if (c is Map) ConsentSummary.fromJson(c.cast<String, dynamic>()),
    ];
  }

  @override
  Future<ConsentDocument> preview(String id) async => ConsentDocument.fromJson(await _api.post<Json>('/dc/consents/${Uri.encodeComponent(id)}/preview'));
}
