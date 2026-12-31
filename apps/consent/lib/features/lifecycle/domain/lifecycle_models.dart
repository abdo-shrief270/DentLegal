import 'dart:typed_data';

import '../../consents/domain/consent_models.dart';

/// After signing (docs/dental-consent-api.md §12): the signed document, its files and their verification, and the
/// records that follow a signed consent (withdrawal, addendum, corrected consent).

/// `kind` of a stored file of a record.
enum ConsentFileKind {
  finalPdf('final_pdf'),
  jsonExport('json_export'),
  examSheet('exam_sheet'),

  /// A kind this build does not know.
  other('other');

  const ConsentFileKind(this.code);

  final String code;

  static ConsentFileKind parse(String? v) => values.firstWhere((k) => k.code == v, orElse: () => other);
}

/// A row of `GET /dc/consents/{id}/files`: [url] is a 5-minute signed link bound to the caller.
class ConsentFileLink {
  const ConsentFileLink({required this.id, required this.kind, required this.size, this.sha256, this.createdAt, required this.url});

  final String id;
  final ConsentFileKind kind;
  final int size;
  final String? sha256;
  final DateTime? createdAt;
  final String url;

  static ConsentFileLink fromJson(Map<String, dynamic> j) => ConsentFileLink(
    id: j['id'] as String? ?? '',
    kind: ConsentFileKind.parse(j['kind'] as String?),
    size: (j['size'] as num?)?.toInt() ?? 0,
    sha256: j['sha256'] as String?,
    createdAt: _date(j['created_at']),
    url: j['url'] as String? ?? '',
  );
}

/// `GET /dc/consents/{id}/verification`: the stored PDF read back and hashed again, and the event chain checked.
class ConsentVerification {
  const ConsentVerification({
    required this.number,
    this.signedAt,
    this.verificationCode,
    this.storedSha256,
    this.computedSha256,
    required this.matches,
    required this.chainOk,
  });

  final String number;
  final DateTime? signedAt;
  final String? verificationCode;
  final String? storedSha256;
  final String? computedSha256;
  final bool matches;
  final bool chainOk;

  /// The file is the one stored at signing and the record's history is intact.
  bool get ok => matches && chainOk;

  static ConsentVerification fromJson(Map<String, dynamic> j) => ConsentVerification(
    number: j['number'] as String? ?? '',
    signedAt: _date(j['signed_at']),
    verificationCode: j['verification_code'] as String?,
    storedSha256: j['stored_sha256'] as String?,
    computedSha256: j['computed_sha256'] as String?,
    matches: j['matches'] == true,
    chainOk: j['chain_ok'] == true,
  );
}

/// The body of `POST …/addendum`: the Arabic text and the reason are required, the English text optional.
class AddendumInput {
  const AddendumInput({required this.textAr, this.textEn, required this.reason});

  final String textAr;
  final String? textEn;
  final String reason;

  static const maxText = 2000;
  static const maxReason = 500;

  Map<String, Object?> toJson() => {
    'text_ar': textAr.trim(),
    if (textEn != null && textEn!.trim().isNotEmpty) 'text_en': textEn!.trim(),
    'reason': reason.trim(),
  };
}

/// A withdrawal's optional reason is at most this long.
const maxWithdrawalReason = 500;

/// The body of `POST …/correction`: `POST /dc/consents` without `patient_id` (the same patient).
Map<String, Object?> correctionBody(NewConsent consent) => {...consent.toJson()}..remove('patient_id');

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;

/// The §12 routes for a record after signing. Errors stay `ApiError`s: 409 `consent_not_signed`, `withdrawal_exists`
/// (`details.consent_id`), `correction_exists`, 422 `template_not_published` (`details.template_kind`), 422
/// `validation_failed`, 403 `doctor_required` / `grant_required`.
abstract interface class ConsentLifecycleRepository {
  /// `GET /dc/consents/{id}/document`: the current revision before signing, the snapshot once signed.
  Future<ConsentDocument> document(String consentId);

  /// `GET /dc/consents/{id}/files`.
  Future<List<ConsentFileLink>> files(String consentId);

  /// `GET /dc/consents/{id}/verification`.
  Future<ConsentVerification> verification(String consentId);

  /// `POST /dc/consents/{id}/withdrawal` → the new withdrawal record (a draft).
  Future<Consent> withdrawal(String consentId, {String? reason});

  /// `POST /dc/consents/{id}/addendum` → the new addendum record (a draft).
  Future<Consent> addendum(String consentId, AddendumInput input);

  /// `POST /dc/consents/{id}/correction` → the corrected consent (a draft that supersedes this one once signed).
  Future<Consent> correction(String consentId, NewConsent consent, {required String idempotencyKey});

  /// The bytes behind a file link.
  Future<Uint8List> download(ConsentFileLink file);
}
