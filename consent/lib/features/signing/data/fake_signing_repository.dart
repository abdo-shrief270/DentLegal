import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/fake/fake_latency.dart';
import 'package:image/image.dart' as img;

import '../../consents/data/fake_consent_repository.dart';
import '../../consents/domain/consent_models.dart';
import '../domain/document_hash.dart';
import '../domain/ink.dart';
import '../domain/signing_models.dart';

/// Fake mode (`MOCK_DATA`): the signing session of docs/dental-consent-api.md §11 over the fake records, with the same
/// status rules (§9.1) and error codes as the server: `preview_required`, `revision_conflict`, `document_changed`,
/// `signature_invalid` with its reason, `invalid_transition`, `invalid_state`, `signature_required`,
/// `doctor_required`, and `validation_failed` for the signatory (`prohibited`, `required`, `invalid_format`,
/// `guardian_required`).
///
/// The signature is kept in memory only, until a decline or a send-back deletes it.
class FakeSigningRepository implements SigningRepository {
  FakeSigningRepository({required this.consents, this.latencyMs = 400, DateTime Function()? now, bool Function()? isDoctor})
    : _now = now ?? DateTime.now,
      _isDoctor = isDoctor ?? (() => true);

  final FakeConsentRepository consents;
  final int latencyMs;
  final DateTime Function() _now;
  final bool Function() _isDoctor;

  final Map<String, _Session> _sessions = {};

  /// SHA-256 of every signature image ever accepted: a copy of an earlier one is refused (`reused`).
  final Set<String> _seenSignatures = {};

  /// Every call, for the tests: `present`, `review-complete`, …
  final List<String> calls = [];

  /// The signatory of the last `present` call, for tests.
  SignatoryInput? lastSignatory;

  Future<void> _delay() => latencyMs == 0 ? Future.value() : fakeLatency(latencyMs);

  DateTime get _at => _now().toUtc();

  @override
  Future<PresentedConsent> present(String consentId, SignatoryInput signatory) async {
    await _delay();
    calls.add('present');
    lastSignatory = signatory;
    final r = consents.record(consentId);
    _transition(r, ConsentStatus.draft, ConsentStatus.awaitingPatientReview);
    if (!r.previewedRevisions.contains(r.consent.currentRevisionNo)) {
      throw ApiError(
        'preview_required',
        'يجب فتح المعاينة لهذه النسخة قبل العرض على المريض.',
        status: 409,
        details: {'revision_no': r.consent.currentRevisionNo},
      );
    }
    _validateSignatory(signatory, isMinor: r.consent.isMinor);
    final id = signatory.idNumber?.trim();
    final session = _Session(
      signatory: signatory.role == SignatoryRole.patient
          ? const Signatory(role: SignatoryRole.patient)
          : Signatory(
              role: signatory.role,
              fullName: signatory.fullName?.trim(),
              relation: signatory.relation?.trim(),
              idLast4: id == null || id.length < 4 ? id : id.substring(id.length - 4),
            ),
      revisionNo: r.consent.currentRevisionNo,
    );
    _sessions[consentId] = session;
    consents.setStatus(consentId, ConsentStatus.awaitingPatientReview);
    return PresentedConsent(session: _sessionOf(consentId), document: r.document, documentJson: DocumentHash.documentJson(r.document));
  }

  @override
  Future<SigningSession> reviewComplete(String consentId, {required int revisionNo, required String documentSha256}) async {
    await _delay();
    calls.add('review-complete');
    final r = consents.record(consentId);
    _transition(r, ConsentStatus.awaitingPatientReview, ConsentStatus.awaitingSignature);
    _checkRevision(r, revisionNo, documentSha256);
    _sessions[consentId]!.reviewCompletedAt = _at;
    consents.setStatus(consentId, ConsentStatus.awaitingSignature);
    return _sessionOf(consentId);
  }

  @override
  Future<SigningSession> uploadSignature(String consentId, {required Uint8List png, required int revisionNo}) async {
    await _delay();
    calls.add('signature');
    final r = consents.record(consentId);
    final status = r.consent.summary.status;
    if (status != ConsentStatus.awaitingSignature) {
      throw ApiError('invalid_state', 'لا يمكن رفع التوقيع في هذه المرحلة.', status: 409, details: {'status': status.code});
    }
    _checkRevision(r, revisionNo, null);
    final hash = sha256.convert(png).toString();
    // The same bytes again (a retry after a lost answer) change nothing.
    if (_sessions[consentId]!.signatureSha256 == hash) return _sessionOf(consentId);
    final reason = checkSignatureImage(png);
    if (reason != null) throw signatureInvalid(reason);
    if (!_seenSignatures.add(hash)) throw signatureInvalid('reused');
    _sessions[consentId]!
      ..signature = png
      ..signatureSha256 = hash
      ..signatureCapturedAt = _at;
    return _sessionOf(consentId);
  }

  @override
  Future<SigningSession> confirm(String consentId, {required int revisionNo, required String documentSha256}) async {
    await _delay();
    calls.add('confirm');
    final r = consents.record(consentId);
    _transition(r, ConsentStatus.awaitingSignature, ConsentStatus.awaitingDoctorFinalization);
    final session = _sessions[consentId]!;
    if (session.signature == null) throw const ApiError('signature_required', 'لا يوجد توقيع لهذه الجلسة.', status: 409);
    _checkRevision(r, revisionNo, documentSha256);
    session
      ..confirmedAt = _at
      ..documentSha256 = documentSha256
      ..revisionNo = revisionNo;
    consents.setStatus(consentId, ConsentStatus.awaitingDoctorFinalization);
    return _sessionOf(consentId);
  }

  @override
  Future<void> decline(String consentId, {DeclineReason? reason}) async {
    await _delay();
    calls.add('decline${reason == null ? '' : ':${reason.code}'}');
    final r = consents.record(consentId);
    final from = r.consent.summary.status;
    if (from != ConsentStatus.awaitingPatientReview && from != ConsentStatus.awaitingSignature) throw _invalidTransition(from, ConsentStatus.declined);
    _sessions[consentId]
      ?..signature = null
      ..signatureSha256 = null;
    consents.setStatus(consentId, ConsentStatus.declined);
  }

  @override
  Future<void> sendBack(String consentId) async {
    await _delay();
    calls.add('send-back');
    if (!_isDoctor()) throw const ApiError('doctor_required', 'هذا الإجراء للطبيب فقط.', status: 403);
    final r = consents.record(consentId);
    _transition(r, ConsentStatus.awaitingDoctorFinalization, ConsentStatus.draft);
    _sessions.remove(consentId);
    consents.setStatus(consentId, ConsentStatus.draft);
  }

  @override
  Future<SigningEvidence> evidence(String consentId) async {
    await _delay();
    consents.record(consentId);
    final s = _sessions[consentId];
    if (s == null) throw const ApiError('not_found', 'العنصر المطلوب غير موجود.', status: 404);
    return SigningEvidence(
      signatory: s.signatory,
      signatureUrl: s.signature == null ? null : 'data:image/png;base64,${base64Encode(s.signature!)}',
      reviewCompletedAt: s.reviewCompletedAt,
      signatureCapturedAt: s.signatureCapturedAt,
      confirmedAt: s.confirmedAt,
      revisionNo: s.revisionNo,
      documentSha256: s.documentSha256,
    );
  }

  /// The server's check of the uploaded image (`SignatureImage`): a PNG by its signature bytes, ≤ 2 MB, 1,600–4,000 px
  /// wide and 300–2,000 px high, then the ink rules of [SignatureImageRules] on a 400 px copy flattened on white. Null
  /// when it passes, else the `details.reason`.
  static String? checkSignatureImage(Uint8List png) {
    const magic = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    if (png.length > SignatureImageRules.maxBytes || png.length < 8) return 'bad_image';
    for (var i = 0; i < 8; i++) {
      if (png[i] != magic[i]) return 'bad_image';
    }
    final img.Image? image;
    try {
      image = img.PngDecoder().decode(png);
    } on Object {
      return 'bad_image';
    }
    if (image == null ||
        image.width < SignatureImageRules.minWidth ||
        image.width > SignatureImageRules.maxWidth ||
        image.height < SignatureImageRules.minHeight ||
        image.height > SignatureImageRules.maxHeight) {
      return 'bad_image';
    }
    final workHeight = math.max(1, (image.height * SignatureImageRules.workWidth / image.width).round());
    final white = img.Image(width: image.width, height: image.height)..clear(img.ColorRgb8(255, 255, 255));
    final flat = img.compositeImage(white, image.convert(numChannels: 4));
    final work = img.copyResize(flat, width: SignatureImageRules.workWidth, height: workHeight, interpolation: img.Interpolation.average);
    final rgb = work.convert(format: img.Format.uint8, numChannels: 3).getBytes(order: img.ChannelOrder.rgb);
    return SignatureImageRules.check(
      width: work.width,
      height: work.height,
      luminance: (x, y) {
        final i = (y * work.width + x) * 3;
        return 0.299 * rgb[i] + 0.587 * rgb[i + 1] + 0.114 * rgb[i + 2];
      },
    );
  }

  static ApiError signatureInvalid(String reason) => ApiError('signature_invalid', 'التوقيع غير مقبول.', status: 422, details: {'reason': reason});

  SigningSession _sessionOf(String consentId) {
    final s = _sessions[consentId]!;
    return SigningSession(
      consentId: consentId,
      status: consents.record(consentId).consent.summary.status,
      revisionNo: s.revisionNo,
      signatory: s.signatory,
      reviewCompletedAt: s.reviewCompletedAt,
      signatureCapturedAt: s.signatureCapturedAt,
      confirmedAt: s.confirmedAt,
    );
  }

  void _transition(FakeConsentRecord r, ConsentStatus from, ConsentStatus to) {
    final current = r.consent.summary.status;
    if (current != from) throw _invalidTransition(current, to);
  }

  /// `revision_conflict` when the record has moved on, `document_changed` when the hash is not the current document's.
  void _checkRevision(FakeConsentRecord r, int revisionNo, String? documentSha256) {
    final current = r.consent.currentRevisionNo;
    if (revisionNo != current) {
      throw ApiError('revision_conflict', 'تغيّر نص الإقرار بعد عرضه.', status: 409, details: {'current_revision_no': current});
    }
    if (documentSha256 != null && documentSha256.toLowerCase() != DocumentHash.of(r.document)) {
      throw ApiError('document_changed', 'النص المعروض لا يطابق النسخة الحالية.', status: 409, details: {'revision_no': current});
    }
  }

  static ApiError _invalidTransition(ConsentStatus from, ConsentStatus to) =>
      ApiError('invalid_transition', 'لا يمكن تنفيذ هذا الإجراء في حالة الإقرار الحالية.', status: 409, details: {'from': from.code, 'to': to.code});

  static void _validateSignatory(SignatoryInput s, {required bool isMinor}) {
    if (s.role == SignatoryRole.patient) {
      for (final (field, value) in [('full_name', s.fullName), ('relation', s.relation), ('id_number', s.idNumber)]) {
        if (value != null) throw _validation('signatory.$field', 'prohibited');
      }
      if (isMinor) throw _validation('signatory.role', 'guardian_required');
      return;
    }
    String? text(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
    if (text(s.fullName) == null) throw _validation('signatory.full_name', 'required');
    if (text(s.relation) == null) throw _validation('signatory.relation', 'required');
    if (text(s.idNumber) == null) throw _validation('signatory.id_number', 'required');
    if (!RegExp(r'^[12]\d{9}$').hasMatch(s.idNumber!.trim())) throw _validation('signatory.id_number', 'invalid_format');
    // A minor's record is signed by the guardian only.
    if (isMinor && s.role != SignatoryRole.guardian) throw _validation('signatory.role', 'guardian_required');
  }

  static ApiError _validation(String field, String code) => ApiError(
    'validation_failed',
    'البيانات المدخلة غير صحيحة.',
    status: 422,
    details: {
      'fields': {
        field: ['قيمة غير مقبولة.'],
      },
      'codes': {
        field: [code],
      },
    },
  );
}

class _Session {
  _Session({required this.signatory, required this.revisionNo});

  final Signatory signatory;
  int revisionNo;
  DateTime? reviewCompletedAt;
  DateTime? signatureCapturedAt;
  DateTime? confirmedAt;
  String? documentSha256;
  Uint8List? signature;
  String? signatureSha256;
}
