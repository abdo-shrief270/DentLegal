import 'dart:typed_data';

import '../../patients/domain/mobile.dart';
import '../../patients/domain/patient.dart';
import '../../patients/domain/patient_query.dart';
import '../../patients/presentation/widgets/patient_identity_form.dart' show PatientField;

/// The five fields the examination-sheet reading returns (docs/dental-consent-api.md §7, §9.3), with their API keys.
/// The name, the national ID and the mobile are required before the flow continues; the age and the file number
/// may stay empty.
enum OcrField {
  fullName('full_name', PatientField.fullName),
  nationalId('national_id', PatientField.nationalId),
  mobile('mobile', PatientField.mobile),
  age('age', PatientField.age),
  fileNo('medical_file_no', PatientField.fileNo);

  const OcrField(this.key, this.formField);

  /// The key in `fields` and in `corrected_fields`.
  final String key;
  final PatientField formField;
}

/// A box normalised to the image: 0–1, origin top-left.
class NormBox {
  const NormBox(this.x, this.y, this.w, this.h);

  final double x;
  final double y;
  final double w;
  final double h;

  static NormBox? fromJson(Object? json) {
    if (json is! Map) return null;
    double v(String k) => ((json[k] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    return NormBox(v('x'), v('y'), v('w'), v('h'));
  }

  @override
  bool operator ==(Object other) => other is NormBox && other.x == x && other.y == y && other.w == w && other.h == h;

  @override
  int get hashCode => Object.hash(x, y, w, h);

  @override
  String toString() => 'NormBox($x, $y, $w, $h)';
}

/// One field as read: the value (null when it couldn't be read; nothing is guessed), the confidence, the «uncertain»
/// flag and where on the image it was found.
class OcrFieldValue {
  const OcrFieldValue({this.value, this.confidence = 0, this.uncertain = true, this.box});

  final String? value;
  final double confidence;
  final bool uncertain;
  final NormBox? box;

  /// Nothing was read (`value: null`): the field has to be typed if it is required, and may stay empty if not.
  bool get unread => value == null || value!.trim().isEmpty;

  /// Read, but not surely: highlighted, and touched before continuing.
  bool get uncertainRead => !unread && uncertain;

  /// Marked on the review screen: uncertain, or not read at all.
  bool get needsReview => uncertainRead || unread;

  static OcrFieldValue fromJson(Object? json) {
    if (json is! Map) return const OcrFieldValue();
    final value = json['value'];
    return OcrFieldValue(
      // `age` comes as an integer; the others as strings.
      value: switch (value) {
        final String v when v.trim().isNotEmpty => v,
        final num v => '${v.toInt()}',
        _ => null,
      },
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0,
      uncertain: json['uncertain'] as bool? ?? true,
      box: NormBox.fromJson(json['box']),
    );
  }

  /// The values are never part of a log line.
  @override
  String toString() => 'OcrFieldValue(read: ${value != null}, uncertain: $uncertain)';
}

enum OcrStatus { pending, processing, completed, failed, expired, confirmed, unknown }

/// `OcrJob` of docs/dental-consent-api.md §7.
class OcrJob {
  const OcrJob({required this.id, required this.status, this.imageWidth, this.imageHeight, this.fields, this.errorCode});

  final String id;
  final OcrStatus status;
  final int? imageWidth;
  final int? imageHeight;

  /// Only while completed and not expired.
  final Map<OcrField, OcrFieldValue>? fields;
  final String? errorCode;

  static const docgenUnavailable = 'docgen_unavailable';
  static const unreadableImage = 'unreadable_image';

  static OcrJob fromJson(Map<String, dynamic> json) {
    final image = json['image'];
    final fields = json['fields'];
    return OcrJob(
      id: json['id'] as String,
      status: OcrStatus.values.firstWhere((s) => s.name == json['status'], orElse: () => OcrStatus.unknown),
      imageWidth: image is Map ? (image['width'] as num?)?.toInt() : null,
      imageHeight: image is Map ? (image['height'] as num?)?.toInt() : null,
      fields: fields is Map ? {for (final f in OcrField.values) f: OcrFieldValue.fromJson(fields[f.key])} : null,
      errorCode: json['error_code'] as String?,
    );
  }

  /// The form's starting values. An age that isn't a whole number of years 0–120 is left for the user to type.
  NewPatient get initialValues {
    final age = int.tryParse(latinDigits(fields?[OcrField.age]?.value ?? '').trim());
    return NewPatient(
      fullName: fields?[OcrField.fullName]?.value?.trim() ?? '',
      nationalId: fields?[OcrField.nationalId]?.value,
      mobile: fields?[OcrField.mobile]?.value,
      age: age != null && age >= 0 && age <= NewPatient.maxAge ? age : null,
      fileNo: fields?[OcrField.fileNo]?.value,
    );
  }

  /// Read but uncertain: highlighted, and touched before continuing.
  Set<PatientField> get uncertainFields => {
    for (final f in OcrField.values)
      if (fields?[f]?.uncertainRead ?? false) f.formField,
  };

  /// Not read at all: typed by the user (required ones) or left empty (age, file number).
  Set<PatientField> get unreadFields => {
    for (final f in OcrField.values)
      if (fields?[f]?.unread ?? true) f.formField,
  };

  @override
  String toString() => 'OcrJob($id, ${status.name}${errorCode == null ? '' : ', $errorCode'})';
}

/// The fields whose final value differs from what was read (`corrected_fields` of the confirm call, any of the five),
/// compared as the API compares them: names with whitespace collapsed, IDs and file numbers normalised (Latin digits,
/// no spaces or dashes, upper case), mobiles as `+9665XXXXXXXX`, ages as numbers. A field that wasn't read and stays
/// empty is not a correction.
List<String> correctedFields(Map<OcrField, OcrFieldValue>? read, NewPatient confirmed) {
  String? canon(OcrField f, String? v) {
    if (v == null) return null;
    final s = switch (f) {
      OcrField.fullName => latinDigits(v).trim().replaceAll(RegExp(r'\s+'), ' '),
      OcrField.nationalId || OcrField.fileNo => normaliseIdentifier(v),
      OcrField.mobile => SaudiMobile.normalise(v) ?? normaliseIdentifier(v),
      OcrField.age => int.tryParse(latinDigits(v).trim())?.toString() ?? normaliseIdentifier(v),
    };
    return s.isEmpty ? null : s;
  }

  final finalValues = {
    OcrField.fullName: confirmed.fullName,
    OcrField.nationalId: confirmed.nationalId,
    OcrField.mobile: confirmed.mobile,
    OcrField.age: confirmed.age?.toString(),
    OcrField.fileNo: confirmed.fileNo,
  };
  return [
    for (final f in OcrField.values)
      if (canon(f, read?[f]?.value) != canon(f, finalValues[f])) f.key,
  ];
}

/// How the patient's identity was established: read from the examination sheet, or typed in.
enum IdentitySource { ocr, manual }

/// What the identity step hands back: the patient (created or linked), the reading job when there was one, how the
/// identity was established, and whether staff ticked «تم التحقق من وثيقة الهوية».
class IdentityResult {
  const IdentityResult({required this.patientId, this.ocrJobId, required this.identitySource, this.idDocumentChecked = false});

  final String patientId;
  final String? ocrJobId;
  final IdentitySource identitySource;
  final bool idDocumentChecked;

  Map<String, Object?> toJson() => {
    'patient_id': patientId,
    'ocr_job_id': ocrJobId,
    'identity_source': identitySource.name,
    if (idDocumentChecked) 'id_document_checked': true,
  };

  @override
  bool operator ==(Object other) =>
      other is IdentityResult &&
      other.patientId == patientId &&
      other.ocrJobId == ocrJobId &&
      other.identitySource == identitySource &&
      other.idDocumentChecked == idDocumentChecked;

  @override
  int get hashCode => Object.hash(patientId, ocrJobId, identitySource, idDocumentChecked);

  @override
  String toString() => 'IdentityResult(${identitySource.name}, job: ${ocrJobId != null})';
}

/// A 422 `ocr_image_invalid`: `unsupported_type`, `too_large` or `unreadable`.
class OcrImageInvalid implements Exception {
  const OcrImageInvalid(this.reason);
  final String? reason;

  @override
  String toString() => 'OcrImageInvalid($reason)';
}

abstract interface class OcrRepository {
  /// `POST /dc/ocr/jobs`, multipart `image` (a JPEG made by the app). Throws [OcrImageInvalid] on a 422.
  Future<OcrJob> submit(Uint8List jpeg);

  /// `GET /dc/ocr/jobs/{id}`.
  Future<OcrJob> get(String id);

  /// `POST /dc/ocr/jobs/{id}/confirm` with the patient and the corrected fields. A job already confirmed (409
  /// `ocr_job_confirmed`, e.g. a retry after a lost answer) counts as done.
  Future<void> confirm(String id, {required String patientId, required List<String> correctedFields});
}
