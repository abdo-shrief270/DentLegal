import 'dart:typed_data';

import '../../consents/domain/consent_models.dart';

/// The patient signing session of docs/dental-consent-api.md §11. No fingerprint, no OTP, no patient account (§9.1):
/// a drawn signature and an explicit confirmation, on the clinic's device in patient mode.

/// Who signs: the patient, or a guardian or representative (minors and patients who can't sign).
enum SignatoryRole {
  patient,
  guardian,
  representative;

  static SignatoryRole parse(String? v) => switch (v) {
    'guardian' => guardian,
    'representative' => representative,
    _ => patient,
  };
}

/// The signatory as staff enter it before patient mode starts (the body of `present`).
class SignatoryInput {
  const SignatoryInput.patient() : role = SignatoryRole.patient, fullName = null, relation = null, idNumber = null;

  const SignatoryInput({required this.role, this.fullName, this.relation, this.idNumber});

  final SignatoryRole role;
  final String? fullName;
  final String? relation;
  final String? idNumber;

  /// Only the patient's role, or every detail for a guardian or representative.
  Map<String, Object?> toJson() => role == SignatoryRole.patient
      ? {'role': 'patient'}
      : {'role': role.name, 'full_name': fullName?.trim(), 'relation': relation?.trim(), 'id_number': idNumber?.trim()};
}

/// The signatory as the server returns it: the ID number only as its last four digits.
class Signatory {
  const Signatory({required this.role, this.fullName, this.relation, this.idLast4});

  final SignatoryRole role;
  final String? fullName;
  final String? relation;
  final String? idLast4;

  static Signatory fromJson(Object? j) {
    if (j is! Map) return const Signatory(role: SignatoryRole.patient);
    return Signatory(
      role: SignatoryRole.parse(j['role'] as String?),
      fullName: j['full_name'] as String?,
      relation: j['relation'] as String?,
      idLast4: j['id_last4'] as String?,
    );
  }

  Map<String, Object?> toJson() => {'role': role.name, 'full_name': fullName, 'relation': relation, 'id_last4': idLast4};
}

/// `SigningSession` (§11).
class SigningSession {
  const SigningSession({
    required this.consentId,
    required this.status,
    required this.revisionNo,
    required this.signatory,
    this.reviewCompletedAt,
    this.signatureCapturedAt,
    this.confirmedAt,
  });

  final String consentId;
  final ConsentStatus status;
  final int revisionNo;
  final Signatory signatory;
  final DateTime? reviewCompletedAt;
  final DateTime? signatureCapturedAt;
  final DateTime? confirmedAt;

  static SigningSession fromJson(Map<String, dynamic> j) => SigningSession(
    consentId: j['consent_id'] as String? ?? '',
    status: ConsentStatus.parse(j['status'] as String?),
    revisionNo: (j['revision_no'] as num?)?.toInt() ?? 1,
    signatory: Signatory.fromJson(j['signatory']),
    reviewCompletedAt: _date(j['review_completed_at']),
    signatureCapturedAt: _date(j['signature_captured_at']),
    confirmedAt: _date(j['confirmed_at']),
  );

  Map<String, Object?> toJson() => {
    'consent_id': consentId,
    'status': status.code,
    'revision_no': revisionNo,
    'signatory': signatory.toJson(),
    'review_completed_at': reviewCompletedAt?.toIso8601String(),
    'signature_captured_at': signatureCapturedAt?.toIso8601String(),
    'confirmed_at': confirmedAt?.toIso8601String(),
  };
}

/// The result of `present`: the session and the document to show. [documentJson] is the document exactly as the server
/// sent it, which `document_sha256` is computed from.
class PresentedConsent {
  const PresentedConsent({required this.session, required this.document, required this.documentJson});

  final SigningSession session;
  final ConsentDocument document;
  final Map<String, Object?> documentJson;
}

/// `GET /dc/consents/{id}/signing-evidence`.
class SigningEvidence {
  const SigningEvidence({
    required this.signatory,
    this.signatureUrl,
    this.reviewCompletedAt,
    this.signatureCapturedAt,
    this.confirmedAt,
    required this.revisionNo,
    this.documentSha256,
    this.witnesses = const [],
  });

  final Signatory signatory;

  /// A 5-minute link until finalisation (the fake serves a `data:` URI).
  final String? signatureUrl;
  final DateTime? reviewCompletedAt;
  final DateTime? signatureCapturedAt;
  final DateTime? confirmedAt;
  final int revisionNo;
  final String? documentSha256;

  /// The optional witnesses (§11.1), in the order they were added.
  final List<WitnessEvidence> witnesses;

  static SigningEvidence fromJson(Map<String, dynamic> j) => SigningEvidence(
    signatory: Signatory.fromJson(j['signatory']),
    signatureUrl: j['signature_url'] as String?,
    reviewCompletedAt: _date(j['review_completed_at']),
    signatureCapturedAt: _date(j['signature_captured_at']),
    confirmedAt: _date(j['confirmed_at']),
    revisionNo: (j['revision_no'] as num?)?.toInt() ?? 1,
    documentSha256: j['document_sha256'] as String?,
    witnesses: [
      for (final w in (j['witnesses'] as List?) ?? const [])
        if (w is Map) WitnessEvidence(witness: ConsentWitness.fromJson(w.cast<String, dynamic>()), signatureUrl: w['signature_url'] as String?),
    ],
  );
}

/// A witness in the signing evidence, with a 5-minute link to their drawing until finalisation (the fake serves a
/// `data:` URI).
class WitnessEvidence {
  const WitnessEvidence({required this.witness, this.signatureUrl});

  final ConsentWitness witness;
  final String? signatureUrl;
}

/// `reason_code` of a decline; none is also allowed.
enum DeclineReason {
  notReady('not_ready'),
  wantsTime('wants_time'),
  other('other');

  const DeclineReason(this.code);

  final String code;
}

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;

/// The §11 routes. Errors stay `ApiError`s: 409 `preview_required`, `revision_conflict`
/// (`details.current_revision_no`), `document_changed`, `invalid_transition` (`details.from` / `to`), 422
/// `signature_invalid` (`details.reason`: `blank`, `too_small`, `bad_image`, `reused`), 422 `validation_failed`, 403
/// `grant_required`.
abstract interface class SigningRepository {
  /// At most this many witnesses on a consent (§11.1).
  static const maxWitnesses = 2;

  Future<PresentedConsent> present(String consentId, SignatoryInput signatory);

  Future<SigningSession> reviewComplete(String consentId, {required int revisionNo, required String documentSha256});

  /// The PNG (white background, 1,600–4,000 px wide, ≤ 2 MB).
  Future<SigningSession> uploadSignature(String consentId, {required Uint8List png, required int revisionNo});

  Future<SigningSession> confirm(String consentId, {required int revisionNo, required String documentSha256});

  Future<void> decline(String consentId, {DeclineReason? reason});

  Future<void> sendBack(String consentId);

  Future<SigningEvidence> evidence(String consentId);

  /// `POST …/finalize` (§12.1), the doctor only, with the confirmed revision and hash and an `Idempotency-Key`. The
  /// record comes back `signed`. 502 `pdf_failed` / 500 `finalize_failed` leave it as it was (the signature is kept);
  /// 409 `ga_not_signed`, `revision_conflict`, `document_changed`; 403 `doctor_required`.
  Future<Consent> finalize(String consentId, {required int revisionNo, required String documentSha256, required String idempotencyKey});

  /// `POST …/cancel-session` (§12.1): staff left patient mode before the patient confirmed. Back to `draft`; the
  /// temporary signature and the signing party are deleted. Other statuses: 409 `invalid_transition`.
  Future<void> cancelSession(String consentId);

  /// `POST …/witnesses` (§11.1): an optional witness's full name and drawing (the same PNG rules as the signature),
  /// while the record awaits the doctor. 409 `witness_limit` (at most [maxWitnesses]), `invalid_state`; 422
  /// `signature_invalid`, `validation_failed` (`full_name`).
  Future<ConsentWitness> addWitness(String consentId, {required String fullName, required Uint8List png});

  /// `DELETE …/witnesses/{id}` (§11.1): the witness and their drawing go. 409 `invalid_state` once signed.
  Future<void> removeWitness(String consentId, String witnessId);

  /// `POST /dc/me/verify-password` (§12.1): the staff lock's fallback when biometrics are unavailable. Issues no
  /// token. A wrong password is 422 `password_incorrect`.
  Future<void> verifyPassword(String password);
}
