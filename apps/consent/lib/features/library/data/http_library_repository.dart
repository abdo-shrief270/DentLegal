import 'package:dl_core/api/api_client.dart';

import '../domain/library_models.dart';

/// docs/dental-consent-api.md §5, read-only. The clinic and doctor headers are added centrally by the API client.
class HttpLibraryRepository implements LibraryRepository {
  const HttpLibraryRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<Specialty>> specialties() async =>
      _maps(await _api.get<List<dynamic>?>('/dc/specialties')).map(Specialty.fromJson).toList()..sort((a, b) => a.ordinal.compareTo(b.ordinal));

  @override
  Future<List<Procedure>> procedures(String specialtyId) async =>
      _maps(await _api.get<List<dynamic>?>('/dc/procedures', query: {'specialty_id': specialtyId})).map(Procedure.fromJson).toList();

  /// Follows `meta.next_cursor` (Laravel's `cursor` parameter) so a list longer than one page is complete; stops after
  /// [maxPages] pages as a guard.
  @override
  Future<List<TemplateSummary>> templates({String? kind, String? specialtyId, String? q}) async {
    final query = <String, dynamic>{'kind': ?kind, 'specialty_id': ?specialtyId, if (q != null && q.trim().isNotEmpty) 'q': q.trim()};
    final out = <TemplateSummary>[];
    String? cursor;
    for (var page = 0; page < maxPages; page++) {
      final body = await _api.getPage('/dc/templates', query: {...query, 'cursor': ?cursor});
      out.addAll(_maps(body['data'] as List?).map(TemplateSummary.fromJson));
      final meta = body['meta'];
      cursor = meta is Map ? meta['next_cursor'] as String? : null;
      if (cursor == null || cursor.isEmpty) break;
    }
    return out;
  }

  static const maxPages = 10;

  @override
  Future<TemplateDetail> template(String id) async => TemplateDetail.fromJson(await _api.get<Json>('/dc/templates/${Uri.encodeComponent(id)}'));

  static Iterable<Json> _maps(List<dynamic>? list) => (list ?? const []).whereType<Map<dynamic, dynamic>>().map((m) => m.cast<String, dynamic>());
}
