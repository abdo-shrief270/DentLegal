import 'dart:typed_data';

import 'package:dio/dio.dart' show DioMediaType, FormData, MultipartFile;
import 'package:dl_core/api/api_client.dart';

import '../../consents/domain/consent_models.dart';
import '../domain/signing_models.dart';

/// docs/dental-consent-api.md §11. The clinic and doctor headers are added centrally by the API client.
class HttpSigningRepository implements SigningRepository {
  const HttpSigningRepository(this._api);

  final ApiClient _api;

  String _path(String id, String action) => '/dc/consents/${Uri.encodeComponent(id)}/$action';

  @override
  Future<PresentedConsent> present(String consentId, SignatoryInput signatory) async {
    final data = await _api.post<Json>(_path(consentId, 'present'), body: {'signatory': signatory.toJson()});
    final document = (data['document'] as Map).cast<String, Object?>();
    return PresentedConsent(
      session: SigningSession.fromJson((data['session'] as Map).cast<String, dynamic>()),
      document: ConsentDocument.fromJson(document.cast<String, dynamic>()),
      // The hash is taken over the document as sent, not over the app's model of it.
      documentJson: document,
    );
  }

  @override
  Future<SigningSession> reviewComplete(String consentId, {required int revisionNo, required String documentSha256}) async =>
      SigningSession.fromJson(await _api.post<Json>(_path(consentId, 'review-complete'), body: {'revision_no': revisionNo, 'document_sha256': documentSha256}));

  @override
  Future<SigningSession> uploadSignature(String consentId, {required Uint8List png, required int revisionNo}) async {
    final form = FormData.fromMap({
      'image': MultipartFile.fromBytes(png, filename: 'signature.png', contentType: DioMediaType('image', 'png')),
      'revision_no': '$revisionNo',
    });
    return SigningSession.fromJson(await _api.post<Json>(_path(consentId, 'signature'), body: form));
  }

  @override
  Future<SigningSession> confirm(String consentId, {required int revisionNo, required String documentSha256}) async => SigningSession.fromJson(
    await _api.post<Json>(_path(consentId, 'confirm'), body: {'revision_no': revisionNo, 'document_sha256': documentSha256, 'agreed': true}),
  );

  @override
  Future<void> decline(String consentId, {DeclineReason? reason}) =>
      _api.post<Object?>(_path(consentId, 'decline'), body: {if (reason != null) 'reason_code': reason.code});

  @override
  Future<void> sendBack(String consentId) => _api.post<Object?>(_path(consentId, 'send-back'));

  @override
  Future<SigningEvidence> evidence(String consentId) async =>
      SigningEvidence.fromJson(await _api.get<Json>('/dc/consents/${Uri.encodeComponent(consentId)}/signing-evidence'));

  @override
  Future<Consent> finalize(String consentId, {required int revisionNo, required String documentSha256, required String idempotencyKey}) async =>
      Consent.fromJson(
        await _api.post<Json>(
          _path(consentId, 'finalize'),
          body: {'revision_no': revisionNo, 'document_sha256': documentSha256},
          headers: {'Idempotency-Key': idempotencyKey},
        ),
      );

  @override
  Future<void> cancelSession(String consentId) => _api.post<Object?>(_path(consentId, 'cancel-session'));

  @override
  Future<ConsentWitness> addWitness(String consentId, {required String fullName, required Uint8List png}) async {
    final form = FormData.fromMap({
      'full_name': fullName.trim(),
      'image': MultipartFile.fromBytes(png, filename: 'signature.png', contentType: DioMediaType('image', 'png')),
    });
    return ConsentWitness.fromJson(await _api.post<Json>(_path(consentId, 'witnesses'), body: form));
  }

  @override
  Future<void> removeWitness(String consentId, String witnessId) => _api.delete('${_path(consentId, 'witnesses')}/${Uri.encodeComponent(witnessId)}');

  @override
  Future<void> verifyPassword(String password) => _api.post<Object?>('/dc/me/verify-password', body: {'password': password});
}
