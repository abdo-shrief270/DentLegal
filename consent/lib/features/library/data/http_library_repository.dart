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

  @override
  Future<List<TemplateSummary>> templates({String? kind, String? specialtyId, String? q}) async {
    final body = await _api.getPage('/dc/templates', query: {'kind': ?kind, 'specialty_id': ?specialtyId, if (q != null && q.trim().isNotEmpty) 'q': q.trim()});
    return _maps(body['data'] as List?).map(TemplateSummary.fromJson).toList();
  }

  @override
  Future<TemplateDetail> template(String id) async => TemplateDetail.fromJson(await _api.get<Json>('/dc/templates/${Uri.encodeComponent(id)}'));

  static Iterable<Json> _maps(List<dynamic>? list) => (list ?? const []).whereType<Map<dynamic, dynamic>>().map((m) => m.cast<String, dynamic>());
}
