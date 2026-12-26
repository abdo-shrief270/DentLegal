import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../consents/domain/consent_models.dart';

/// `document_sha256` of docs/dental-consent-api.md §11 ("Canonical document"): the SHA-256 of the canonical JSON of
/// the ConsentDocument the patient saw. The same form as the back end's `Records/DocumentHash` (unit-tested against a
/// vector produced by that PHP class), and one class for the app and the fake back end:
///
/// 1. the ConsentDocument JSON exactly as the API returned it, minus `header.clinic.logo.url` (a signed link that
///    changes with every request); `logo` stays, `null` or the object with its other keys (`{"height_mm":18}`);
/// 2. object keys sorted by their UTF-8 bytes at every depth; arrays keep their order (blocks in document order); an
///    empty object stays `{}`, an empty array `[]`;
/// 3. no whitespace; strings in UTF-8 escaping only `"`, `\` and U+0000–U+001F (`\b \f \n \r \t`, else `\u00xx`
///    in lower case), so `/`, Arabic letters and U+2028/U+2029 are written as they are; integers in decimal;
/// 4. the lower-case hex SHA-256 of those bytes.
///
/// The app hashes the document JSON as the server sent it ([ofJson]); the fake builds that JSON from its models with
/// [documentJson], in the server's shape.
abstract final class DocumentHash {
  /// The hash of a ConsentDocument as JSON (`data.document` of `present`).
  static String ofJson(Map<String, Object?> document) => sha256.convert(utf8.encode(canonical(document))).toString();

  /// The hash of a document the app built itself (the fake back end).
  static String of(ConsentDocument document) => ofJson(documentJson(document));

  /// The canonical JSON text of [document] (see the class comment).
  static String canonical(Map<String, Object?> document) => jsonEncode(_sorted(_withoutLogoUrl(document)));

  static Map<String, Object?> _withoutLogoUrl(Map<String, Object?> document) {
    final header = document['header'];
    if (header is! Map) return document;
    final clinic = header['clinic'];
    if (clinic is! Map) return document;
    final logo = clinic['logo'];
    if (logo is! Map) return document;
    return {
      ...document,
      'header': {
        ...header.cast<String, Object?>(),
        'clinic': {
          ...clinic.cast<String, Object?>(),
          'logo': {...logo.cast<String, Object?>()}..remove('url'),
        },
      },
    };
  }

  /// By UTF-8 bytes, as PHP's `ksort(SORT_STRING)` does (UTF-16 order differs above U+FFFF).
  static int _byUtf8(String a, String b) {
    final x = utf8.encode(a), y = utf8.encode(b);
    for (var i = 0; i < x.length && i < y.length; i++) {
      if (x[i] != y[i]) return x[i] - y[i];
    }
    return x.length - y.length;
  }

  static Object? _sorted(Object? value) {
    if (value is Map) {
      final keys = [for (final k in value.keys) '$k']..sort(_byUtf8);
      return {for (final k in keys) k: _sorted(value[k])};
    }
    if (value is List) return [for (final v in value) _sorted(v)];
    return value;
  }

  /// A [ConsentDocument] in the contract's JSON shape (§8), for the fake back end.
  static Map<String, Object?> documentJson(ConsentDocument d) {
    final h = d.header;
    Object? number(double v) => v == v.roundToDouble() ? v.toInt() : v;
    // The server leaves the empty placeholders out of the header (`{"tooth":"36"}`, or `{}`).
    Map<String, Object?> placeholders(ProcedurePlaceholders p) => {
      for (final e in p.toJson().entries)
        if (e.value != null) e.key: e.value,
    };
    return {
      'consent_id': d.consentId,
      'number': d.number,
      'revision_no': d.revisionNo,
      'layout': d.layout.code,
      'watermark': d.watermark,
      'header': {
        'clinic': {
          'name_ar': h.clinicNameAr,
          'name_en': h.clinicNameEn,
          'logo': h.logo == null ? null : {'url': h.logo!.url, 'height_mm': number(h.logo!.heightMm)},
        },
        'doctor': {'name': h.doctorName, 'licence_no': h.doctorLicenceNo},
        'patient': {
          'full_name': h.patientName,
          'national_id': h.patientNationalId,
          'medical_file_no': h.patientFileNo,
          'mobile_masked': h.patientMobileMasked,
          'mobile_owner': h.patientMobileOwner.name,
          'age': h.patientAge,
          'sex': h.patientSex?.name,
        },
        'department': h.department,
        'date': h.date,
        'title_ar': h.titleAr,
        'title_en': h.titleEn,
        'procedures': [
          for (final p in h.procedures)
            {
              'name_ar': p.nameAr,
              'name_en': p.nameEn,
              'placeholders': placeholders(p.placeholders),
              'fields': [for (final f in p.fields) f.toJson()],
            },
        ],
        // A general consent's own template fields; [] on other records.
        'fields': [for (final f in h.fields) f.toJson()],
        // On every document (§12.3): the parent of a withdrawal or addendum, null otherwise.
        'parent': h.parentNumber == null ? null : {'number': h.parentNumber, 'signed_at': h.parentSignedAt?.toUtc().toIso8601String()},
      },
      'blocks': [
        for (final b in d.blocks)
          {
            'key': b.key,
            'group': b.group.name,
            'procedure_index': b.procedureIndex,
            'section_type': b.sectionType,
            'condition': _snake(b.condition.name),
            'dedupe_key': b.dedupeKey,
            'edit_policy': _snake(b.editPolicy.name),
            'mandatory': b.mandatory,
            'review_on_change': b.reviewOnChange,
            'body_ar': b.bodyAr,
            'body_en': b.bodyEn,
            'source': {'template_id': b.source.templateId, 'version_id': b.source.versionId, 'section_id': b.source.sectionId},
          },
      ],
    };
  }

  /// `localAnaesthesia` → `local_anaesthesia`, as the API spells enum values.
  static String _snake(String name) => name.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');
}
