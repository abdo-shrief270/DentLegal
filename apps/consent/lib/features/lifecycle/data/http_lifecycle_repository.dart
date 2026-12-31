import 'dart:typed_data';

import 'package:dio/dio.dart' show DioException, DioExceptionType, Options, ResponseType;
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';

import '../../consents/domain/consent_models.dart';
import '../domain/lifecycle_models.dart';

/// docs/dental-consent-api.md §12.1 and §12.3. The clinic and doctor headers are added centrally by the API client.
class HttpLifecycleRepository implements ConsentLifecycleRepository {
  const HttpLifecycleRepository(this._api);

  final ApiClient _api;

  String _path(String id, String action) => '/dc/consents/${Uri.encodeComponent(id)}/$action';

  @override
  Future<ConsentDocument> document(String consentId) async => ConsentDocument.fromJson(await _api.get<Json>(_path(consentId, 'document')));

  @override
  Future<List<ConsentFileLink>> files(String consentId) async {
    final data = await _api.get<List<dynamic>?>(_path(consentId, 'files'));
    return [
      for (final f in data ?? const [])
        if (f is Map) ConsentFileLink.fromJson(f.cast<String, dynamic>()),
    ];
  }

  @override
  Future<ConsentVerification> verification(String consentId) async => ConsentVerification.fromJson(await _api.get<Json>(_path(consentId, 'verification')));

  @override
  Future<Consent> withdrawal(String consentId, {String? reason}) async {
    final r = reason?.trim();
    return Consent.fromJson(await _api.post<Json>(_path(consentId, 'withdrawal'), body: {if (r != null && r.isNotEmpty) 'reason': r}));
  }

  @override
  Future<Consent> addendum(String consentId, AddendumInput input) async =>
      Consent.fromJson(await _api.post<Json>(_path(consentId, 'addendum'), body: input.toJson()));

  @override
  Future<Consent> correction(String consentId, NewConsent consent, {required String idempotencyKey}) async =>
      Consent.fromJson(await _api.post<Json>(_path(consentId, 'correction'), body: correctionBody(consent), headers: {'Idempotency-Key': idempotencyKey}));

  /// The signed link needs no token; it is fetched as bytes with the same client (an absolute URL ignores the base).
  @override
  Future<Uint8List> download(ConsentFileLink file) async {
    try {
      final response = await _api.dio.get<List<int>>(file.url, options: Options(responseType: ResponseType.bytes));
      return Uint8List.fromList(response.data ?? const []);
    } on DioException catch (e) {
      if (e.response == null) {
        throw e.type == DioExceptionType.receiveTimeout || e.type == DioExceptionType.connectionTimeout ? ApiError.timeout : ApiError.network;
      }
      // An expired link (after 5 minutes) answers 403: the caller asks for a fresh one.
      throw ApiError('file_link_failed', 'تعذّر تنزيل الملف.', status: e.response!.statusCode);
    }
  }
}
