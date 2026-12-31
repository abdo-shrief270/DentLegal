import 'package:freezed_annotation/freezed_annotation.dart';

part 'library_models.freezed.dart';

/// The template library as the app reads it (docs/dental-consent-api.md §5). Names and texts always come in pairs:
/// Arabic and English, whatever the app's language.

@freezed
abstract class Specialty with _$Specialty {
  const factory Specialty({required String id, required String code, required String nameAr, required String nameEn, @Default(0) int ordinal}) = _Specialty;

  const Specialty._();

  static Specialty fromJson(Map<String, dynamic> j) => Specialty(
    id: j['id'] as String,
    code: j['code'] as String? ?? '',
    nameAr: j['name_ar'] as String? ?? '',
    nameEn: j['name_en'] as String? ?? '',
    ordinal: (j['ordinal'] as num?)?.toInt() ?? 0,
  );

  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;
}

@freezed
abstract class Procedure with _$Procedure {
  const factory Procedure({
    required String id,
    required String specialtyId,
    required String code,
    required String nameAr,
    required String nameEn,
    @Default(false) bool localAnaesthesiaDefault,
    @Default(false) bool radiographyDefault,
    String? templateId,

    /// The form fields of the version the procedure's template opens with (`fields` of `GET /dc/procedures`).
    @Default(<TemplateField>[]) List<TemplateField> fields,
  }) = _Procedure;

  const Procedure._();

  static Procedure fromJson(Map<String, dynamic> j) => Procedure(
    id: j['id'] as String,
    specialtyId: j['specialty_id'] as String? ?? '',
    code: j['code'] as String? ?? '',
    nameAr: j['name_ar'] as String? ?? '',
    nameEn: j['name_en'] as String? ?? '',
    localAnaesthesiaDefault: j['local_anaesthesia_default'] == true,
    radiographyDefault: j['radiography_default'] == true,
    templateId: j['template_id'] as String?,
    fields: TemplateField.listFromJson(j['fields']),
  );

  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;
}

/// The kind of a template field (`@field` in docs/dental-consent-template-format.md): several boxes, one choice, or
/// a line of text.
enum TemplateFieldType {
  checkboxes,
  choice,
  text;

  /// Null for a type this build does not know: such a field is not shown.
  static TemplateFieldType? parse(Object? v) => switch (v) {
    'checkboxes' => checkboxes,
    'choice' => choice,
    'text' => text,
    _ => null,
  };
}

/// One option of a checkboxes or choice field.
@freezed
abstract class FieldOption with _$FieldOption {
  const factory FieldOption({required String key, required String labelAr, required String labelEn}) = _FieldOption;

  const FieldOption._();

  String label(String languageCode) => languageCode == 'ar' ? labelAr : labelEn;

  Map<String, Object?> toJson() => {'key': key, 'label_ar': labelAr, 'label_en': labelEn};
}

/// A form field a procedure template declares (docs/dental-consent-api.md §5 `Field`): the boxes of the paper form the
/// doctor ticks or fills under the procedure.
@freezed
abstract class TemplateField with _$TemplateField {
  const factory TemplateField({
    required String key,
    required TemplateFieldType type,
    required String labelAr,
    required String labelEn,

    /// `required` in the API: the consent can't be created without an answer.
    @Default(false) bool isRequired,

    /// «أخرى / Other» with a free text (checkboxes and choice only).
    @Default(false) bool allowsOther,
    @Default(<FieldOption>[]) List<FieldOption> options,
  }) = _TemplateField;

  const TemplateField._();

  /// An «Other» text takes up to 80 characters; a text field up to 120.
  static const otherMaxLength = 80;
  static const textMaxLength = 120;

  String label(String languageCode) => languageCode == 'ar' ? labelAr : labelEn;

  /// Null for an unknown type.
  static TemplateField? fromJson(Map<String, dynamic> j) {
    final type = TemplateFieldType.parse(j['type']);
    if (type == null) return null;
    return TemplateField(
      key: j['key'] as String? ?? '',
      type: type,
      labelAr: j['label_ar'] as String? ?? '',
      labelEn: j['label_en'] as String? ?? '',
      isRequired: j['required'] == true,
      allowsOther: j['other'] == true,
      options: [
        for (final o in (j['options'] as List?) ?? const [])
          if (o is Map) FieldOption(key: o['key'] as String? ?? '', labelAr: o['label_ar'] as String? ?? '', labelEn: o['label_en'] as String? ?? ''),
      ],
    );
  }

  /// The known fields of a `fields` list, in order.
  static List<TemplateField> listFromJson(Object? list) => [
    for (final f in list is List ? list : const [])
      if (f is Map) ?TemplateField.fromJson(f.cast<String, dynamic>()),
  ];

  Map<String, Object?> toJson() => {
    'key': key,
    'type': type.name,
    'label_ar': labelAr,
    'label_en': labelEn,
    'required': isRequired,
    'other': allowsOther,
    'options': [for (final o in options) o.toJson()],
  };
}

@freezed
abstract class TemplateSummary with _$TemplateSummary {
  const factory TemplateSummary({
    required String id,
    required String code,
    required String kind,
    String? specialtyId,
    String? procedureId,
    required String titleAr,
    required String titleEn,
    int? currentVersionNo,
    @Default(false) bool isDraft,

    /// The form fields of the version shown (`fields` of `GET /dc/templates`): a general template's are asked in the
    /// wizard when it is chosen.
    @Default(<TemplateField>[]) List<TemplateField> fields,
  }) = _TemplateSummary;

  const TemplateSummary._();

  static TemplateSummary fromJson(Map<String, dynamic> j) => TemplateSummary(
    id: j['id'] as String,
    code: j['code'] as String? ?? '',
    kind: j['kind'] as String? ?? 'procedure',
    specialtyId: j['specialty_id'] as String?,
    procedureId: j['procedure_id'] as String?,
    titleAr: j['title_ar'] as String? ?? '',
    titleEn: j['title_en'] as String? ?? '',
    currentVersionNo: (j['current_version_no'] as num?)?.toInt(),
    isDraft: j['is_draft'] == true,
    fields: TemplateField.listFromJson(j['fields']),
  );

  String title(String languageCode) => languageCode == 'ar' ? titleAr : titleEn;

  /// A general anaesthesia consent (`kind=ga`): separate, never merged into a treatment consent.
  bool get isGa => kind == 'ga';
}

/// Where a section appears (`SectionCondition` in the back end): always, or only when local anaesthesia or
/// radiography is planned (plan §6.2), or the patient is a minor.
enum SectionCondition {
  always,
  localAnaesthesia,
  radiography,
  minor,

  /// A value this build does not know; shown without a badge.
  other;

  static SectionCondition parse(String? v) => switch (v) {
    'always' || null => always,
    'local_anaesthesia' => localAnaesthesia,
    'radiography' => radiography,
    'minor' => minor,
    _ => other,
  };
}

/// What the doctor may change in a section (plan §6.4, `EditPolicy` in the back end).
enum EditPolicy {
  locked,
  editable,
  additionOnly,
  deletionRestricted,
  other;

  static EditPolicy parse(String? v) => switch (v) {
    'locked' => locked,
    'editable' => editable,
    'addition_only' => additionOnly,
    'deletion_restricted' => deletionRestricted,
    _ => other,
  };
}

@freezed
abstract class TemplateSection with _$TemplateSection {
  const factory TemplateSection({
    required String id,
    required int ordinal,
    required String sectionType,
    @Default(SectionCondition.always) SectionCondition condition,
    String? dedupeKey,
    required String bodyAr,
    required String bodyEn,
    @Default(EditPolicy.locked) EditPolicy editPolicy,
    @Default(false) bool mandatory,
    @Default(false) bool reviewOnChange,
  }) = _TemplateSection;

  static TemplateSection fromJson(Map<String, dynamic> j) => TemplateSection(
    id: j['id'] as String,
    ordinal: (j['ordinal'] as num?)?.toInt() ?? 0,
    sectionType: j['section_type'] as String? ?? 'general',
    condition: SectionCondition.parse(j['condition'] as String?),
    dedupeKey: j['dedupe_key'] as String?,
    bodyAr: j['body_ar'] as String? ?? '',
    bodyEn: j['body_en'] as String? ?? '',
    editPolicy: EditPolicy.parse(j['edit_policy'] as String?),
    mandatory: j['mandatory'] == true,
    reviewOnChange: j['review_on_change'] == true,
  );
}

@freezed
abstract class TemplateVersion with _$TemplateVersion {
  const factory TemplateVersion({
    required String id,
    required int versionNo,
    required String status,
    @Default('side_by_side') String layout,
    String? approvedOn,
    @Default(<TemplateSection>[]) List<TemplateSection> sections,

    /// The template's form fields, filled under the procedure in the wizard.
    @Default(<TemplateField>[]) List<TemplateField> fields,
  }) = _TemplateVersion;

  const TemplateVersion._();

  /// The template's own layout (`LanguageLayout`): `side_by_side` (the default) or `sequential`. Wide screens start in
  /// it; the reader can switch.
  bool get sideBySide => layout != 'sequential';

  bool get isDraft => status == 'draft';

  static TemplateVersion fromJson(Map<String, dynamic> j) => TemplateVersion(
    id: j['id'] as String,
    versionNo: (j['version_no'] as num?)?.toInt() ?? 1,
    status: j['status'] as String? ?? 'published',
    layout: j['layout'] as String? ?? 'side_by_side',
    approvedOn: j['approved_on'] as String?,
    sections: [
      for (final s in (j['sections'] as List?) ?? const [])
        if (s is Map) TemplateSection.fromJson(s.cast<String, dynamic>()),
    ]..sort((a, b) => a.ordinal.compareTo(b.ordinal)),
    fields: TemplateField.listFromJson(j['fields']),
  );
}

/// `GET /dc/templates/{id}`: the summary fields plus the current version with its sections.
@freezed
abstract class TemplateDetail with _$TemplateDetail {
  const factory TemplateDetail({required TemplateSummary summary, required TemplateVersion version}) = _TemplateDetail;

  static TemplateDetail fromJson(Map<String, dynamic> j) =>
      TemplateDetail(summary: TemplateSummary.fromJson(j), version: TemplateVersion.fromJson((j['version'] as Map).cast<String, dynamic>()));
}

abstract interface class LibraryRepository {
  /// `GET /dc/specialties`, ordered by `ordinal`.
  Future<List<Specialty>> specialties();

  /// `GET /dc/procedures?specialty_id=`.
  Future<List<Procedure>> procedures(String specialtyId);

  /// `GET /dc/templates?kind=&specialty_id=&q=`, the first page.
  Future<List<TemplateSummary>> templates({String? kind, String? specialtyId, String? q});

  /// `GET /dc/templates/{id}`. A template with no published version (outside a demo clinic) is a 409
  /// `template_not_published` `ApiError`.
  Future<TemplateDetail> template(String id);
}
