import 'package:freezed_annotation/freezed_annotation.dart';

import '../../library/domain/library_models.dart';
import '../../patients/domain/patient.dart' show MobileOwner, PatientSex;

part 'consent_models.freezed.dart';

/// Consent records as the app reads and creates them (docs/dental-consent-api.md §8). Document texts always come in
/// pairs, Arabic and English, whatever the app's language.

/// `kind`: a treatment consent, a general consent (from a `kind=general` template), the linked general
/// anaesthesia consent the server creates when GA is planned, or, after signing (§12.3), a withdrawal of a signed
/// consent or an addendum to it.
enum ConsentKind {
  treatment,
  general,
  ga,
  withdrawal,
  addendum;

  static ConsentKind parse(String? v) => switch (v) {
    'general' => general,
    'ga' => ga,
    'withdrawal' => withdrawal,
    'addendum' => addendum,
    _ => treatment,
  };

  /// A record that hangs off a signed one (§12.3): it shows its parent's number and signing date.
  bool get isFollowUp => this == withdrawal || this == addendum;
}

/// The statuses of docs/dental-consent-api.md §9.1 (CR-1). Only `draft` is created in this phase; the rest are listed so
/// the filters are ready. An unknown value (one this build does not know) is [other].
enum ConsentStatus {
  draft('draft'),
  awaitingPatientReview('awaiting_patient_review'),
  awaitingSignature('awaiting_signature'),
  awaitingDoctorFinalization('awaiting_doctor_finalization'),
  signed('signed'),
  declined('declined'),
  withdrawn('withdrawn'),
  superseded('superseded'),

  /// A value this build does not know.
  other('other');

  const ConsentStatus(this.code);

  final String code;

  static ConsentStatus parse(String? v) => values.firstWhere((s) => s.code == v, orElse: () => other);
}

/// `side_by_side` (Arabic on the right, English on the left) or `sequential` (Arabic, then English).
enum LanguageLayout {
  sideBySide('side_by_side'),
  sequential('sequential');

  const LanguageLayout(this.code);

  final String code;

  static LanguageLayout parse(String? v) => v == 'sequential' ? sequential : sideBySide;
}

/// The `{tooth, area}` blanks of one procedure. Empty values are null.
@freezed
abstract class ProcedurePlaceholders with _$ProcedurePlaceholders {
  const factory ProcedurePlaceholders({String? tooth, String? area}) = _ProcedurePlaceholders;

  const ProcedurePlaceholders._();

  static ProcedurePlaceholders fromJson(Object? j) {
    if (j is! Map) return const ProcedurePlaceholders();
    String? text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
    return ProcedurePlaceholders(tooth: text(j['tooth']), area: text(j['area']));
  }

  /// Both keys, always, as the contract's example shows.
  Map<String, Object?> toJson() => {'tooth': tooth, 'area': area};

  bool get isEmpty => tooth == null && area == null;
}

/// The doctor's answer to one template field (docs/dental-consent-api.md §8 `procedures.*.fields`), as the wizard
/// holds it: the ticked option keys (one for a choice), whether «Other» is on and its text, or a text field's value.
@freezed
abstract class FieldAnswer with _$FieldAnswer {
  const factory FieldAnswer({
    @Default(<String>[]) List<String> options,
    @Default(false) bool otherChosen,
    @Default('') String other,
    @Default('') String text,
  }) = _FieldAnswer;

  const FieldAnswer._();

  bool _hasOther(TemplateField f) => f.allowsOther && otherChosen && other.trim().isNotEmpty;

  /// Something is ticked or written that the request would send.
  bool isAnswered(TemplateField f) => toJson(f) != null;

  /// The answer in the request's shape, or null when there is nothing to send: checkboxes `{options, other?}` (the
  /// options in the template's order), choice `{option}` or `{other}`, text the trimmed value.
  Object? toJson(TemplateField f) {
    switch (f.type) {
      case TemplateFieldType.text:
        final t = text.trim();
        return t.isEmpty ? null : t;
      case TemplateFieldType.choice:
        final option = f.options.map((o) => o.key).where(options.contains).firstOrNull;
        if (option != null && !otherChosen) return {'option': option};
        return _hasOther(f) ? {'other': other.trim()} : null;
      case TemplateFieldType.checkboxes:
        final ticked = [
          for (final o in f.options)
            if (options.contains(o.key)) o.key,
        ];
        if (ticked.isEmpty && !_hasOther(f)) return null;
        return {'options': ticked, if (_hasOther(f)) 'other': other.trim()};
    }
  }

  /// An answer as the server stores it (`Consent.procedures[].fields`), for a corrected consent.
  static FieldAnswer fromJson(TemplateField f, Object? j) {
    String? str(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    switch (f.type) {
      case TemplateFieldType.text:
        return FieldAnswer(text: str(j) ?? '');
      case TemplateFieldType.choice:
        if (j is String) return FieldAnswer(options: [j]);
        if (j is! Map) return const FieldAnswer();
        final option = str(j['option']);
        final other = str(j['other']);
        return FieldAnswer(options: [?option], otherChosen: option == null && other != null, other: other ?? '');
      case TemplateFieldType.checkboxes:
        final list = j is List ? j : (j is Map && j['options'] is List ? j['options'] as List : const []);
        final other = j is Map ? str(j['other']) : null;
        return FieldAnswer(options: [...list.whereType<String>()], otherChosen: other != null, other: other ?? '');
    }
  }
}

/// One procedure of `POST /dc/consents`, in the doctor's order.
@freezed
abstract class NewConsentProcedure with _$NewConsentProcedure {
  const factory NewConsentProcedure({
    required String procedureId,
    @Default(ProcedurePlaceholders()) ProcedurePlaceholders placeholders,

    /// The answers to the template's fields, already in the request's shape (`{key: answer}`); sent when not empty.
    @Default(<String, Object?>{}) Map<String, Object?> fields,
  }) = _NewConsentProcedure;

  const NewConsentProcedure._();

  Map<String, Object?> toJson() => {'procedure_id': procedureId, 'placeholders': placeholders.toJson(), if (fields.isNotEmpty) 'fields': fields};
}

/// The body of `POST /dc/consents`.
@freezed
abstract class NewConsent with _$NewConsent {
  const factory NewConsent({
    required String patientId,
    @Default(ConsentKind.treatment) ConsentKind kind,
    String? generalTemplateId,
    @Default(<NewConsentProcedure>[]) List<NewConsentProcedure> procedures,
    @Default(false) bool localAnaesthesia,
    @Default(false) bool radiography,
    @Default(false) bool gaPlanned,
    @Default(false) bool isMinor,
    @Default(LanguageLayout.sideBySide) LanguageLayout languageLayout,
    @Default('manual') String identitySource,
    String? ocrJobId,

    /// «تم التحقق من وثيقة الهوية» was ticked in the patient step (§9.2): sent only when true.
    @Default(false) bool idDocumentChecked,

    /// «القسم / الوحدة / Dept.» of the form's header, trimmed; sent only when given.
    String? department,

    /// A general consent's answers to its template's fields, in the request's shape (`{key: answer}`); sent when not
    /// empty, and only with a general consent.
    @Default(<String, Object?>{}) Map<String, Object?> fields,
  }) = _NewConsent;

  const NewConsent._();

  /// Exactly the contract's keys. A general consent sends no procedures (an empty list) and a treatment consent no
  /// general template (null). `id_document_checked` only when ticked, `department` only when given, `fields` only for
  /// a general consent with answers.
  Map<String, Object?> toJson() => {
    'patient_id': patientId,
    'kind': kind.name,
    'general_template_id': kind == ConsentKind.general ? generalTemplateId : null,
    'procedures': kind == ConsentKind.treatment ? [for (final p in procedures) p.toJson()] : const <Object>[],
    'local_anaesthesia': localAnaesthesia,
    'radiography': radiography,
    'ga_planned': gaPlanned,
    'is_minor': isMinor,
    'language_layout': languageLayout.code,
    'identity_source': identitySource,
    'ocr_job_id': identitySource == 'ocr' ? ocrJobId : null,
    if (idDocumentChecked) 'id_document_checked': true,
    if (department != null && department!.trim().isNotEmpty) 'department': department!.trim(),
    if (kind == ConsentKind.general && fields.isNotEmpty) 'fields': fields,
  };
}

/// A row of `GET /dc/consents`.
@freezed
abstract class ConsentSummary with _$ConsentSummary {
  const factory ConsentSummary({
    required String id,
    required String number,
    @Default(ConsentKind.treatment) ConsentKind kind,
    @Default(ConsentStatus.draft) ConsentStatus status,
    required String patientId,
    required String patientName,
    @Default(0) int proceduresCount,
    String? gaConsentId,
    String? parentId,
    DateTime? createdAt,
    DateTime? updatedAt,

    /// §12.1: set once the doctor finalised the record.
    DateTime? signedAt,
  }) = _ConsentSummary;

  const ConsentSummary._();

  static ConsentSummary fromJson(Map<String, dynamic> j) {
    final patient = j['patient'] is Map ? (j['patient'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    return ConsentSummary(
      id: j['id'] as String,
      number: j['number'] as String? ?? '',
      kind: ConsentKind.parse(j['kind'] as String?),
      status: ConsentStatus.parse(j['status'] as String?),
      patientId: patient['id'] as String? ?? '',
      patientName: patient['full_name'] as String? ?? '',
      proceduresCount: (j['procedures_count'] as num?)?.toInt() ?? 0,
      gaConsentId: j['ga_consent_id'] as String?,
      parentId: j['parent_id'] as String?,
      createdAt: _date(j['created_at']),
      updatedAt: _date(j['updated_at']),
      signedAt: _date(j['signed_at']),
    );
  }

  /// Linked to a general anaesthesia consent: either this is the GA record, or it has one.
  bool get hasGaLink => kind == ConsentKind.ga || gaConsentId != null;
}

/// One procedure of a [Consent], with the template version it was composed from.
@freezed
abstract class ConsentProcedure with _$ConsentProcedure {
  const factory ConsentProcedure({
    required String procedureId,
    required String code,
    required String nameAr,
    required String nameEn,
    String? templateId,
    String? templateVersionId,
    int? versionNo,
    @Default(false) bool isDraft,
    @Default(ProcedurePlaceholders()) ProcedurePlaceholders placeholders,

    /// The answers to the template's fields as stored (`{key: answer}`), and that version's field definitions.
    @Default(<String, Object?>{}) Map<String, Object?> fields,
    @Default(<TemplateField>[]) List<TemplateField> templateFields,
  }) = _ConsentProcedure;

  const ConsentProcedure._();

  static ConsentProcedure fromJson(Map<String, dynamic> j) => ConsentProcedure(
    procedureId: j['procedure_id'] as String? ?? '',
    code: j['code'] as String? ?? '',
    nameAr: j['name_ar'] as String? ?? '',
    nameEn: j['name_en'] as String? ?? '',
    templateId: j['template_id'] as String?,
    templateVersionId: j['template_version_id'] as String?,
    versionNo: (j['version_no'] as num?)?.toInt(),
    isDraft: j['is_draft'] == true,
    placeholders: ProcedurePlaceholders.fromJson(j['placeholders']),
    fields: j['fields'] is Map ? (j['fields'] as Map).cast<String, Object?>() : const {},
    templateFields: TemplateField.listFromJson(j['template_fields']),
  );

  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;
}

/// `GET /dc/consents/{id}` and the result of `POST /dc/consents`.
@freezed
abstract class Consent with _$Consent {
  const factory Consent({
    required ConsentSummary summary,
    String? doctorId,
    @Default('') String doctorName,
    String? clinicId,
    @Default('') String clinicNameAr,
    String? clinicNameEn,
    @Default(<ConsentProcedure>[]) List<ConsentProcedure> procedures,

    /// A general consent: the template it was made from (`general_template`; null on other records and on servers
    /// before it), the answers to its fields as stored (`{key: answer}`) and that version's field definitions.
    TemplateSummary? generalTemplate,
    @Default(<String, Object?>{}) Map<String, Object?> fields,
    @Default(<TemplateField>[]) List<TemplateField> templateFields,
    @Default(false) bool localAnaesthesia,
    @Default(false) bool radiography,
    @Default(false) bool gaPlanned,
    @Default(false) bool isMinor,
    @Default(LanguageLayout.sideBySide) LanguageLayout languageLayout,

    /// «القسم / الوحدة», as given at creation.
    String? department,
    @Default('manual') String identitySource,
    @Default(1) int currentRevisionNo,
    @Default(false) bool usesDraftContent,
    DateTime? signedAt,

    /// `DCV-` and 10 characters, once signed (§12.1).
    String? verificationCode,
    String? pdfSha256,

    /// The doctor who gave the final approval.
    String? finalizedById,
    String? finalizedByName,
    DateTime? withdrawnAt,
    DateTime? supersededAt,

    /// The corrected consent that replaced this one.
    String? supersededById,

    /// The signed consent this corrected one replaces (§12.3).
    String? supersedesId,

    /// The GA, withdrawal and addendum records hanging off this one.
    @Default(<ConsentChild>[]) List<ConsentChild> children,

    /// The optional witnesses (§11.1), in the order they were added.
    @Default(<ConsentWitness>[]) List<ConsentWitness> witnesses,

    /// IANA name; times are shown in it (§9.6).
    @Default(Consent.defaultTimezone) String clinicTimezone,
  }) = _Consent;

  const Consent._();

  static Consent fromJson(Map<String, dynamic> j) {
    final doctor = j['doctor'] is Map ? (j['doctor'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    final clinic = j['clinic'] is Map ? (j['clinic'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    return Consent(
      summary: ConsentSummary.fromJson(j),
      doctorId: doctor['id'] as String?,
      doctorName: doctor['name'] as String? ?? '',
      clinicId: clinic['id'] as String?,
      clinicNameAr: clinic['name_ar'] as String? ?? '',
      clinicNameEn: clinic['name_en'] as String?,
      procedures: [
        for (final p in (j['procedures'] as List?) ?? const [])
          if (p is Map) ConsentProcedure.fromJson(p.cast<String, dynamic>()),
      ],
      generalTemplate: switch (j['general_template']) {
        final Map t when t['id'] is String => TemplateSummary.fromJson({...t.cast<String, dynamic>(), 'kind': 'general', 'fields': j['template_fields']}),
        _ => null,
      },
      fields: j['fields'] is Map ? (j['fields'] as Map).cast<String, Object?>() : const {},
      templateFields: TemplateField.listFromJson(j['template_fields']),
      localAnaesthesia: j['local_anaesthesia'] == true,
      radiography: j['radiography'] == true,
      gaPlanned: j['ga_planned'] == true,
      isMinor: j['is_minor'] == true,
      languageLayout: LanguageLayout.parse(j['language_layout'] as String?),
      department: j['department'] as String?,
      identitySource: j['identity_source'] as String? ?? 'manual',
      currentRevisionNo: (j['current_revision_no'] as num?)?.toInt() ?? 1,
      usesDraftContent: j['uses_draft_content'] == true,
      signedAt: _date(j['signed_at']),
      verificationCode: j['verification_code'] as String?,
      pdfSha256: j['pdf_sha256'] as String?,
      finalizedById: j['finalized_by'] is Map ? (j['finalized_by'] as Map)['id'] as String? : null,
      finalizedByName: j['finalized_by'] is Map ? (j['finalized_by'] as Map)['name'] as String? : null,
      withdrawnAt: _date(j['withdrawn_at']),
      supersededAt: _date(j['superseded_at']),
      supersededById: j['superseded_by_id'] as String?,
      supersedesId: j['supersedes_id'] as String?,
      children: [
        for (final c in (j['children'] as List?) ?? const [])
          if (c is Map) ConsentChild.fromJson(c.cast<String, dynamic>()),
      ],
      witnesses: [
        for (final w in (j['witnesses'] as List?) ?? const [])
          if (w is Map) ConsentWitness.fromJson(w.cast<String, dynamic>()),
      ],
      clinicTimezone: switch (clinic['timezone']) {
        final String tz when tz.isNotEmpty => tz,
        _ => defaultTimezone,
      },
    );
  }

  static const defaultTimezone = 'Asia/Riyadh';

  String get id => summary.id;

  bool get isSigned => summary.status == ConsentStatus.signed;

  bool get isDraft => summary.status == ConsentStatus.draft;
}

/// A record hanging off a consent (`children` of §12.1): its GA record, withdrawals and addenda.
@freezed
abstract class ConsentChild with _$ConsentChild {
  const factory ConsentChild({required String id, required String number, required ConsentKind kind, required ConsentStatus status}) = _ConsentChild;

  static ConsentChild fromJson(Map<String, dynamic> j) => ConsentChild(
    id: j['id'] as String? ?? '',
    number: j['number'] as String? ?? '',
    kind: ConsentKind.parse(j['kind'] as String?),
    status: ConsentStatus.parse(j['status'] as String?),
  );
}

/// An optional witness of a consent (§11.1): the full name typed for them and when they signed. Their drawing is only
/// in the signing evidence (until finalisation) and in the final PDF.
@freezed
abstract class ConsentWitness with _$ConsentWitness {
  const factory ConsentWitness({required String id, required String fullName, DateTime? signedAt}) = _ConsentWitness;

  static ConsentWitness fromJson(Map<String, dynamic> j) =>
      ConsentWitness(id: j['id'] as String? ?? '', fullName: j['full_name'] as String? ?? '', signedAt: _date(j['signed_at']));
}

/// A page of `GET /dc/consents`.
@freezed
abstract class ConsentPage with _$ConsentPage {
  const factory ConsentPage({@Default(<ConsentSummary>[]) List<ConsentSummary> items, String? nextCursor}) = _ConsentPage;
}

/// `sort` of the records search (§12.4): newest created first (the default) or newest signed first.
enum ConsentSort {
  createdAt('created_at'),
  signedAt('signed_at');

  const ConsentSort(this.code);

  final String code;
}

/// The filters of `GET /dc/consents` (§8, §12.4), all optional and AND-ed. Empty lists and nulls: no filter. Dates are
/// calendar days in the clinic's time zone, inclusive.
@freezed
abstract class ConsentQuery with _$ConsentQuery {
  const factory ConsentQuery({
    /// A consent number (exact or prefix), or a patient's national ID, mobile, file number or name words.
    String? q,
    @Default(<ConsentStatus>[]) List<ConsentStatus> statuses,
    @Default(<ConsentKind>[]) List<ConsentKind> kinds,
    String? patientId,
    String? procedureId,
    String? specialtyId,
    DateTime? createdFrom,
    DateTime? createdTo,
    DateTime? signedFrom,
    DateTime? signedTo,
    bool? hasGa,

    /// Only patients with a recorded age match an age filter.
    int? ageMin,
    int? ageMax,
    @Default(ConsentSort.createdAt) ConsentSort sort,
  }) = _ConsentQuery;

  const ConsentQuery._();

  Map<String, dynamic> toParams({String? cursor}) {
    final text = q?.trim();
    return {
      if (text != null && text.isNotEmpty) 'q': text,
      if (statuses.isNotEmpty) 'status': statuses.map((s) => s.code).join(','),
      if (kinds.isNotEmpty) 'kind': kinds.map((k) => k.name).join(','),
      'patient_id': ?patientId,
      'procedure_id': ?procedureId,
      'specialty_id': ?specialtyId,
      'from': ?_day(createdFrom),
      'to': ?_day(createdTo),
      'signed_from': ?_day(signedFrom),
      'signed_to': ?_day(signedTo),
      if (hasGa != null) 'has_ga': hasGa! ? '1' : '0',
      'age_min': ?ageMin,
      'age_max': ?ageMax,
      if (sort != ConsentSort.createdAt) 'sort': sort.code,
      'cursor': ?cursor,
    };
  }

  /// How many filters of the sheet are set (not the text, the patient or the sort).
  int get filterCount => [
    statuses.isNotEmpty,
    kinds.isNotEmpty,
    procedureId != null || specialtyId != null,
    createdFrom != null || createdTo != null,
    signedFrom != null || signedTo != null,
    hasGa != null,
    ageMin != null || ageMax != null,
  ].where((b) => b).length;

  bool get hasText => (q?.trim() ?? '').isNotEmpty;

  /// Narrowed by anything at all (text or filters).
  bool get isNarrowed => hasText || filterCount > 0;

  static String? _day(DateTime? d) =>
      d == null ? null : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// Where a block comes from: the template version and section behind it.
@freezed
abstract class BlockSource with _$BlockSource {
  const factory BlockSource({String? templateId, String? versionId, String? sectionId}) = _BlockSource;

  static BlockSource fromJson(Object? j) => j is Map
      ? BlockSource(templateId: j['template_id'] as String?, versionId: j['version_id'] as String?, sectionId: j['section_id'] as String?)
      : const BlockSource();
}

/// Where a block sits in the document: under a procedure, in the LA or radiography module, in the general part, or
/// one of the doctor's own additions blocks (`x<n>`, §10), which stays where it was inserted.
enum BlockGroup {
  procedure,
  module,
  general,
  additions;

  static BlockGroup parse(String? v) => switch (v) {
    'module' => module,
    'general' => general,
    'additions' => additions,
    _ => procedure,
  };
}

/// One composed block of a [ConsentDocument].
@freezed
abstract class ConsentBlock with _$ConsentBlock {
  const factory ConsentBlock({
    required String key,
    @Default(BlockGroup.procedure) BlockGroup group,
    int? procedureIndex,
    required String sectionType,
    @Default(SectionCondition.always) SectionCondition condition,
    String? dedupeKey,
    @Default(EditPolicy.locked) EditPolicy editPolicy,
    @Default(false) bool mandatory,
    @Default(false) bool reviewOnChange,
    required String bodyAr,
    required String bodyEn,
    @Default(BlockSource()) BlockSource source,
  }) = _ConsentBlock;

  const ConsentBlock._();

  static ConsentBlock fromJson(Map<String, dynamic> j) => ConsentBlock(
    key: j['key'] as String? ?? '',
    group: BlockGroup.parse(j['group'] as String?),
    procedureIndex: (j['procedure_index'] as num?)?.toInt(),
    sectionType: j['section_type'] as String? ?? 'general',
    condition: SectionCondition.parse(j['condition'] as String?),
    dedupeKey: j['dedupe_key'] as String?,
    editPolicy: EditPolicy.parse(j['edit_policy'] as String?),
    mandatory: j['mandatory'] == true,
    reviewOnChange: j['review_on_change'] == true,
    bodyAr: j['body_ar'] as String? ?? '',
    bodyEn: j['body_en'] as String? ?? '',
    source: BlockSource.fromJson(j['source']),
  );

  /// The questions, acknowledgements and signature blocks that close the document (composer rule 5).
  static const closingTypes = ['patient_questions', 'patient_ack', 'doctor_ack', 'guardian'];

  bool get isClosing => closingTypes.contains(sectionType);

  /// The module a module block belongs to: `la` or `rad` (from its key, `m.la…` / `m.rad…`), else by its type.
  String? get module {
    if (group != BlockGroup.module) return null;
    if (key.startsWith('m.la')) return 'la';
    if (key.startsWith('m.rad')) return 'rad';
    return sectionType == 'radiography' ? 'rad' : 'la';
  }
}

@freezed
abstract class HeaderLogo with _$HeaderLogo {
  const factory HeaderLogo({required String url, @Default(18) double heightMm}) = _HeaderLogo;
}

/// One option of a [HeaderField], ticked or not.
@freezed
abstract class HeaderFieldOption with _$HeaderFieldOption {
  const factory HeaderFieldOption({required String key, required String labelAr, required String labelEn, @Default(false) bool checked}) = _HeaderFieldOption;

  const HeaderFieldOption._();

  String label(String languageCode) => languageCode == 'ar' ? labelAr : labelEn;
}

/// A template field as the document froze it (`header.procedures[].fields`, and `header.fields` of a general consent): self-contained, every option listed with
/// whether it is ticked, like the paper form.
@freezed
abstract class HeaderField with _$HeaderField {
  const factory HeaderField({
    required String key,
    required String type,
    required String labelAr,
    required String labelEn,
    @Default(<HeaderFieldOption>[]) List<HeaderFieldOption> options,
    String? other,
    String? text,
  }) = _HeaderField;

  const HeaderField._();

  String label(String languageCode) => languageCode == 'ar' ? labelAr : labelEn;

  bool get isText => type == 'text';

  /// Nothing ticked or written.
  bool get isEmpty => options.every((o) => !o.checked) && other == null && text == null;

  static HeaderField fromJson(Map<String, dynamic> j) {
    String? str(Object? v) => v is String && v.isNotEmpty ? v : null;
    return HeaderField(
      key: j['key'] as String? ?? '',
      type: j['type'] as String? ?? 'text',
      labelAr: j['label_ar'] as String? ?? '',
      labelEn: j['label_en'] as String? ?? '',
      options: [
        for (final o in (j['options'] as List?) ?? const [])
          if (o is Map)
            HeaderFieldOption(
              key: o['key'] as String? ?? '',
              labelAr: o['label_ar'] as String? ?? '',
              labelEn: o['label_en'] as String? ?? '',
              checked: o['checked'] == true,
            ),
      ],
      other: str(j['other']),
      text: str(j['text']),
    );
  }

  /// The server's shape, for the fake back end's document hash.
  Map<String, Object?> toJson() => {
    'key': key,
    'type': type,
    'label_ar': labelAr,
    'label_en': labelEn,
    'options': [
      for (final o in options) {'key': o.key, 'label_ar': o.labelAr, 'label_en': o.labelEn, 'checked': o.checked},
    ],
    'other': other,
    'text': text,
  };

  /// The header form of [f] answered with [answer] (the stored `{key: answer}` value), as the server resolves it.
  static HeaderField resolve(TemplateField f, Object? answer) {
    final a = FieldAnswer.fromJson(f, answer);
    final other = f.allowsOther && f.type != TemplateFieldType.text && a.other.trim().isNotEmpty ? a.other.trim() : null;
    final chosen = f.type == TemplateFieldType.choice ? a.options.take(1).toSet() : a.options.toSet();
    return HeaderField(
      key: f.key,
      type: f.type.name,
      labelAr: f.labelAr,
      labelEn: f.labelEn,
      options: [for (final o in f.options) HeaderFieldOption(key: o.key, labelAr: o.labelAr, labelEn: o.labelEn, checked: chosen.contains(o.key))],
      other: other,
      text: f.type == TemplateFieldType.text && a.text.trim().isNotEmpty ? a.text.trim() : null,
    );
  }
}

@freezed
abstract class HeaderProcedure with _$HeaderProcedure {
  const factory HeaderProcedure({
    required String nameAr,
    required String nameEn,
    @Default(ProcedurePlaceholders()) ProcedurePlaceholders placeholders,

    /// The procedure's template fields, resolved (empty on documents made before fields existed).
    @Default(<HeaderField>[]) List<HeaderField> fields,
  }) = _HeaderProcedure;
}

/// The document header: clinic branding, doctor, patient, department, date, title and procedures.
@freezed
abstract class DocumentHeader with _$DocumentHeader {
  const factory DocumentHeader({
    required String clinicNameAr,
    String? clinicNameEn,
    HeaderLogo? logo,
    required String doctorName,
    String? doctorLicenceNo,
    required String patientName,

    /// In full: the document shows the national ID whole and the mobile masked (§9.5).
    String? patientNationalId,

    /// The last four digits, from servers before §9.5.
    String? patientNationalIdLast4,
    String? patientFileNo,

    /// `05• ••• 4417`.
    String? patientMobileMasked,
    @Default(MobileOwner.patient) MobileOwner patientMobileOwner,

    /// Null when unknown; never calculated.
    int? patientAge,

    /// «الجنس / Sex»; null when not recorded or on documents made before it existed.
    PatientSex? patientSex,

    /// «القسم / الوحدة / Dept.» (`header.department`); null when not given.
    String? department,
    String? date,
    required String titleAr,
    required String titleEn,
    @Default(<HeaderProcedure>[]) List<HeaderProcedure> procedures,

    /// A general consent's own template fields, resolved (`header.fields`); empty on other records and on documents
    /// made before they existed.
    @Default(<HeaderField>[]) List<HeaderField> fields,

    /// A withdrawal or addendum names the signed consent it refers to (`header.parent`, §12.3).
    String? parentNumber,
    DateTime? parentSignedAt,
  }) = _DocumentHeader;

  static DocumentHeader fromJson(Map<String, dynamic> j) {
    Map<String, dynamic> map(Object? v) => v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    final clinic = map(j['clinic']);
    final logo = clinic['logo'] is Map ? map(clinic['logo']) : null;
    final doctor = map(j['doctor']);
    final patient = map(j['patient']);
    final parent = j['parent'] is Map ? map(j['parent']) : null;
    return DocumentHeader(
      clinicNameAr: clinic['name_ar'] as String? ?? '',
      clinicNameEn: clinic['name_en'] as String?,
      logo: logo == null || logo['url'] is! String ? null : HeaderLogo(url: logo['url'] as String, heightMm: (logo['height_mm'] as num?)?.toDouble() ?? 18),
      doctorName: doctor['name'] as String? ?? '',
      doctorLicenceNo: doctor['licence_no'] as String?,
      patientName: patient['full_name'] as String? ?? '',
      patientNationalId: patient['national_id'] as String?,
      patientNationalIdLast4: patient['national_id_last4'] as String?,
      patientFileNo: patient['medical_file_no'] as String?,
      patientMobileMasked: patient['mobile_masked'] as String?,
      patientMobileOwner: MobileOwner.parse(patient['mobile_owner']),
      patientAge: (patient['age'] as num?)?.toInt(),
      patientSex: PatientSex.parse(patient['sex']),
      department: j['department'] is String && (j['department'] as String).trim().isNotEmpty ? (j['department'] as String).trim() : null,
      date: j['date'] as String?,
      titleAr: j['title_ar'] as String? ?? '',
      titleEn: j['title_en'] as String? ?? '',
      procedures: [
        for (final p in (j['procedures'] as List?) ?? const [])
          if (p is Map)
            HeaderProcedure(
              nameAr: p['name_ar'] as String? ?? '',
              nameEn: p['name_en'] as String? ?? '',
              placeholders: ProcedurePlaceholders.fromJson(p['placeholders']),
              fields: [
                for (final f in (p['fields'] as List?) ?? const [])
                  if (f is Map) HeaderField.fromJson(f.cast<String, dynamic>()),
              ],
            ),
      ],
      fields: [
        for (final f in (j['fields'] as List?) ?? const [])
          if (f is Map) HeaderField.fromJson(f.cast<String, dynamic>()),
      ],
      parentNumber: parent?['number'] as String?,
      parentSignedAt: _date(parent?['signed_at']),
    );
  }
}

/// `signed` of `GET /dc/consents/{id}/document` (§12.1): set once the record is signed.
@freezed
abstract class DocumentSigned with _$DocumentSigned {
  const factory DocumentSigned({DateTime? signedAt, String? verificationCode, String? pdfSha256}) = _DocumentSigned;

  static DocumentSigned? fromJson(Object? j) => j is Map
      ? DocumentSigned(signedAt: _date(j['signed_at']), verificationCode: j['verification_code'] as String?, pdfSha256: j['pdf_sha256'] as String?)
      : null;
}

/// `POST /dc/consents/{id}/preview`: the current revision composed for display.
@freezed
abstract class ConsentDocument with _$ConsentDocument {
  const factory ConsentDocument({
    required String consentId,
    required String number,
    @Default(1) int revisionNo,
    @Default(LanguageLayout.sideBySide) LanguageLayout layout,
    String? watermark,
    required DocumentHeader header,
    @Default(<ConsentBlock>[]) List<ConsentBlock> blocks,

    /// Only from `GET …/document` of a signed record: the snapshot's signing details.
    DocumentSigned? signed,
  }) = _ConsentDocument;

  const ConsentDocument._();

  static ConsentDocument fromJson(Map<String, dynamic> j) => ConsentDocument(
    consentId: j['consent_id'] as String? ?? '',
    number: j['number'] as String? ?? '',
    revisionNo: (j['revision_no'] as num?)?.toInt() ?? 1,
    layout: LanguageLayout.parse(j['layout'] as String?),
    watermark: j['watermark'] as String?,
    header: DocumentHeader.fromJson(j['header'] is Map ? (j['header'] as Map).cast<String, dynamic>() : const {}),
    blocks: [
      for (final b in (j['blocks'] as List?) ?? const [])
        if (b is Map) ConsentBlock.fromJson(b.cast<String, dynamic>()),
    ],
    signed: DocumentSigned.fromJson(j['signed']),
  );

  bool get isDraft => watermark == 'draft';
}

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;

abstract interface class ConsentRepository {
  /// `POST /dc/consents` with an `Idempotency-Key`. Errors stay `ApiError`s (422 `template_not_published` with
  /// `details.procedure_id`, 403 `entitlement_required` / `grant_required`, 422 `validation_failed`, `ocr_job_invalid`).
  Future<Consent> create(NewConsent consent, {required String idempotencyKey});

  /// `GET /dc/consents`, newest first, one page.
  Future<ConsentPage> list(ConsentQuery query, {String? cursor});

  /// `GET /dc/consents/{id}`.
  Future<Consent> get(String id);

  /// `POST /dc/consents/{id}/preview`. A record that is no longer a draft is a 409 `consent_not_draft`.
  Future<ConsentDocument> preview(String id);

  /// `GET /dc/patients/{patient}/consents` (§12.4): all of that patient's records, newest first.
  Future<List<ConsentSummary>> patientConsents(String patientId);
}
