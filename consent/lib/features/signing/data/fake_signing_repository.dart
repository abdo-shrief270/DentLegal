import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/fake/fake_latency.dart';
import 'package:image/image.dart' as img;

import '../../auth/data/fake_auth_repository.dart';
import '../../consents/data/fake_consent_repository.dart';
import '../../lifecycle/data/fake_pdf.dart';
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
///
/// Phase 5 (§12.1): `finalize` (the doctor only; `ga_not_signed`, `revision_conflict`, `document_changed`, and
/// `pdf_failed` on demand through [failFinalize]), which stores a synthetic PDF and JSON export, sets the verification
/// code, deletes the signature and applies the parent effects of a withdrawal or a corrected consent;
/// `cancel-session`; and `verify-password` against [passwordOk].
///
/// Witnesses (§11.1): up to two while the record awaits the doctor, with `invalid_state`, `witness_limit`,
/// `signature_invalid` and `validation_failed` (`full_name`); kept on the record's `witnesses`, discarded with the
/// session, and their drawings deleted on finalisation like the signature.
class FakeSigningRepository implements SigningRepository {
  FakeSigningRepository({
    required this.consents,
    this.latencyMs = 400,
    this.finalizeLatencyMs,
    DateTime Function()? now,
    bool Function()? isDoctor,
    bool Function(String password)? passwordOk,
  }) : _now = now ?? DateTime.now,
       _isDoctor = isDoctor ?? (() => true),
       _passwordOk = passwordOk ?? ((p) => p == FakeAuthRepository.demoPassword);

  final FakeConsentRepository consents;
  final int latencyMs;

  /// The PDF takes a few seconds on the server; the fake waits this long (default: twice [latencyMs]).
  final int? finalizeLatencyMs;
  final DateTime Function() _now;
  final bool Function() _isDoctor;
  final bool Function(String password) _passwordOk;

  /// The next this many finalisations fail with 502 `pdf_failed` (docgen down), changing nothing.
  int failFinalize = 0;

  final Map<String, Consent> _finalized = {};
  int _codes = 0;

  final Map<String, _Session> _sessions = {};
  int _witnessIds = 0;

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
    consents
      ..setStatus(consentId, ConsentStatus.awaitingPatientReview)
      ..update(consentId, (c) => c.copyWith(witnesses: const []));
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
    consents
      ..setStatus(consentId, ConsentStatus.draft)
      ..update(consentId, (c) => c.copyWith(witnesses: const []));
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
      witnesses: [
        for (final w in s.witnesses) WitnessEvidence(witness: w.witness, signatureUrl: w.png == null ? null : 'data:image/png;base64,${base64Encode(w.png!)}'),
      ],
    );
  }

  @override
  Future<ConsentWitness> addWitness(String consentId, {required String fullName, required Uint8List png}) async {
    await _delay();
    calls.add('witness-add');
    final r = consents.record(consentId);
    final status = r.consent.summary.status;
    final name = fullName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) throw _validation('full_name', 'required');
    if (name.length > 160) throw _validation('full_name', 'max');
    if (!RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(name)) throw _validation('full_name', 'invalid');
    final reason = checkSignatureImage(png);
    if (reason != null) throw signatureInvalid(reason);
    if (status != ConsentStatus.awaitingDoctorFinalization) throw _witnessState(status);
    final session = _sessions[consentId]!;
    final hash = sha256.convert(png).toString();
    // The same drawing again (a retry after a lost answer) is the same witness.
    for (final w in session.witnesses) {
      if (w.sha256 == hash && w.png != null) return w.witness;
    }
    if (session.witnesses.length >= SigningRepository.maxWitnesses) {
      throw const ApiError('witness_limit', 'يمكن إضافة شاهدَين على الأكثر.', status: 409, details: {'max': SigningRepository.maxWitnesses});
    }
    if (!_seenSignatures.add(hash)) throw signatureInvalid('reused');
    final witness = ConsentWitness(id: 'w-${++_witnessIds}', fullName: name, signedAt: _at);
    session.witnesses.add(_Witness(witness: witness, png: png, sha256: hash));
    _syncWitnesses(consentId);
    return witness;
  }

  @override
  Future<void> removeWitness(String consentId, String witnessId) async {
    await _delay();
    calls.add('witness-remove');
    final r = consents.record(consentId);
    final session = _sessions[consentId];
    final index = session?.witnesses.indexWhere((w) => w.witness.id == witnessId) ?? -1;
    if (index < 0) throw const ApiError('not_found', 'العنصر المطلوب غير موجود.', status: 404);
    final status = r.consent.summary.status;
    if (status != ConsentStatus.awaitingDoctorFinalization) throw _witnessState(status);
    session!.witnesses.removeAt(index);
    _syncWitnesses(consentId);
  }

  void _syncWitnesses(String consentId) =>
      consents.update(consentId, (c) => c.copyWith(witnesses: [for (final w in _sessions[consentId]!.witnesses) w.witness]));

  static ApiError _witnessState(ConsentStatus status) =>
      ApiError('invalid_state', 'لا يمكن تعديل الشهود في هذه المرحلة.', status: 409, details: {'status': status.code});

  @override
  Future<Consent> finalize(String consentId, {required int revisionNo, required String documentSha256, required String idempotencyKey}) async {
    final wait = finalizeLatencyMs ?? latencyMs * 2;
    if (wait > 0) await Future<void>.delayed(Duration(milliseconds: wait));
    calls.add('finalize');
    if (_finalized[idempotencyKey] case final replay?) return replay;
    if (!_isDoctor()) throw const ApiError('doctor_required', 'هذا الإجراء للطبيب فقط.', status: 403);
    final r = consents.record(consentId);
    _transition(r, ConsentStatus.awaitingDoctorFinalization, ConsentStatus.signed);
    final session = _sessions[consentId];
    if (session == null || session.confirmedAt == null) {
      throw const ApiError('confirmation_required', 'لم يؤكّد المريض موافقته بعد.', status: 409);
    }
    if (session.signature == null) throw const ApiError('signature_required', 'لا يوجد توقيع لهذه الجلسة.', status: 409);
    // The confirmed revision and hash, and still the current ones.
    if (revisionNo != session.revisionNo || revisionNo != r.consent.currentRevisionNo) {
      throw ApiError('revision_conflict', 'تغيّر نص الإقرار بعد تأكيد المريض.', status: 409, details: {'current_revision_no': r.consent.currentRevisionNo});
    }
    if (documentSha256.toLowerCase() != session.documentSha256 || documentSha256.toLowerCase() != DocumentHash.of(r.document)) {
      throw ApiError('document_changed', 'النص لا يطابق ما أكّده المريض.', status: 409, details: {'revision_no': revisionNo});
    }
    final gaId = r.consent.summary.gaConsentId;
    if (r.consent.gaPlanned && gaId != null && consents.record(gaId).consent.summary.status != ConsentStatus.signed) {
      throw ApiError('ga_not_signed', 'يجب اعتماد إقرار التخدير العام أولاً.', status: 409, details: {'ga_consent_id': gaId});
    }
    if (failFinalize > 0) {
      failFinalize--;
      throw const ApiError('pdf_failed', 'تعذّر إنشاء ملف PDF. لم يُعتمد الإقرار بعد.', status: 502);
    }
    final at = _at;
    final code = _verificationCode(consentId);
    final number = r.consent.summary.number;
    final pdf = FakePdf.build([
      'Dental Consent - demo file (synthetic data)',
      'Number: $number',
      'Revision: $revisionNo',
      'Signed at (UTC): ${at.toIso8601String()}',
      'Verification code: $code',
      for (final (i, w) in session.witnesses.indexed) 'Witness ${i + 1} signed at (UTC): ${w.witness.signedAt?.toIso8601String()}',
    ]);
    final pdfSha = sha256.convert(pdf).toString();
    final snapshot = r.document;
    final export = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'number': number,
          'revision_no': revisionNo,
          'document_sha256': documentSha256.toLowerCase(),
          'signed_at': at.toIso8601String(),
          'verification_code': code,
          'pdf_sha256': pdfSha,
          'witnesses': [
            for (final w in session.witnesses)
              {'full_name': w.witness.fullName, 'signature_sha256': w.sha256, 'signed_at': w.witness.signedAt?.toIso8601String()},
          ],
          'document': DocumentHash.documentJson(snapshot),
        }),
      ),
    );
    r.signed = FakeSigned(snapshot: snapshot, pdf: pdf, json: export, pdfSha256: pdfSha, verificationCode: code, signedAt: at);
    consents.update(
      consentId,
      (c) => c.copyWith(
        summary: c.summary.copyWith(status: ConsentStatus.signed),
        signedAt: at,
        verificationCode: code,
        pdfSha256: pdfSha,
        finalizedById: c.doctorId,
        finalizedByName: c.doctorName,
      ),
    );
    // After commit: the temporary signatures (the signatory's and the witnesses') are deleted; only the PDF keeps them.
    session
      ..signature = null
      ..signatureSha256 = null;
    for (final w in session.witnesses) {
      w.png = null;
    }
    // A signed withdrawal withdraws its parent; a signed corrected consent supersedes the one it replaces.
    final parentId = r.consent.summary.parentId;
    if (r.consent.summary.kind == ConsentKind.withdrawal && parentId != null) {
      consents.update(
        parentId,
        (c) => c.copyWith(
          summary: c.summary.copyWith(status: ConsentStatus.withdrawn),
          withdrawnAt: at,
        ),
      );
    }
    if (r.consent.supersedesId case final old?) {
      consents.update(
        old,
        (c) => c.copyWith(
          summary: c.summary.copyWith(status: ConsentStatus.superseded),
          supersededAt: at,
          supersededById: consentId,
        ),
      );
    }
    final result = consents.withChildren(consents.record(consentId).consent);
    _finalized[idempotencyKey] = result;
    return result;
  }

  /// `DCV-` and 10 Crockford base-32 characters.
  String _verificationCode(String consentId) {
    const alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
    final bytes = sha256.convert(utf8.encode('$consentId#${++_codes}#${_at.microsecondsSinceEpoch}')).bytes;
    return 'DCV-${[for (var i = 0; i < 10; i++) alphabet[bytes[i] % 32]].join()}';
  }

  @override
  Future<void> cancelSession(String consentId) async {
    await _delay();
    calls.add('cancel-session');
    final r = consents.record(consentId);
    final from = r.consent.summary.status;
    if (from != ConsentStatus.awaitingPatientReview && from != ConsentStatus.awaitingSignature) throw _invalidTransition(from, ConsentStatus.draft);
    _sessions.remove(consentId);
    consents
      ..setStatus(consentId, ConsentStatus.draft)
      ..update(consentId, (c) => c.copyWith(witnesses: const []));
  }

  @override
  Future<void> verifyPassword(String password) async {
    await _delay();
    calls.add('verify-password');
    if (!_passwordOk(password)) throw const ApiError('password_incorrect', 'كلمة المرور غير صحيحة.', status: 422);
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
  final List<_Witness> witnesses = [];
}

class _Witness {
  _Witness({required this.witness, required this.png, required this.sha256});

  final ConsentWitness witness;

  /// Deleted on finalisation, like the signature.
  Uint8List? png;
  final String sha256;
}
