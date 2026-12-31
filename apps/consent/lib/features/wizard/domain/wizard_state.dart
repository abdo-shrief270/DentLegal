import 'dart:math';

import 'package:freezed_annotation/freezed_annotation.dart';

import '../../consents/domain/consent_models.dart';
import '../../library/domain/library_models.dart';
import '../../patients/domain/patient.dart';

part 'wizard_state.freezed.dart';

/// The steps of «إقرار جديد» (plan story C5.4). A general consent has no procedures step.
enum WizardStep { patient, type, procedures, questions, layout, review }

/// Why a step can't be left yet.
enum WizardIssue { noPatient, noGeneralTemplate, generalRequiredField, noProcedures, tooManyProcedures, invalidTooth, areaTooLong, requiredField }

/// A chosen procedure, its optional blanks as typed, and the answers to its template's form fields.
@freezed
abstract class WizardProcedure with _$WizardProcedure {
  const factory WizardProcedure({
    required Procedure procedure,
    @Default('') String tooth,
    @Default('') String area,

    /// By field key; a field not answered yet has no entry.
    @Default(<String, FieldAnswer>{}) Map<String, FieldAnswer> answers,
  }) = _WizardProcedure;

  const WizardProcedure._();

  /// The template's form fields (`@field`), in order.
  List<TemplateField> get fields => procedure.fields;

  FieldAnswer answerOf(String key) => answers[key] ?? const FieldAnswer();

  /// The required fields still without an answer.
  List<TemplateField> get missingRequired => [
    for (final f in fields)
      if (f.isRequired && !answerOf(f.key).isAnswered(f)) f,
  ];

  /// `procedures.*.fields` of the request: the answered fields only.
  Map<String, Object?> get fieldsJson => {for (final f in fields) f.key: ?answerOf(f.key).toJson(f)};

  /// The tooth blank is valid: empty, or FDI tooth numbers (two digits, permanent 11–48, primary 51–85).
  bool get toothValid => tooth.trim().isEmpty || ToothNumbers.normalise(tooth) != null;

  bool get areaValid => area.trim().length <= WizardState.maxAreaLength;

  ProcedurePlaceholders get placeholders {
    final t = tooth.trim().isEmpty ? null : ToothNumbers.normalise(tooth);
    final a = area.trim().isEmpty ? null : area.trim();
    return ProcedurePlaceholders(tooth: t, area: a);
  }
}

/// FDI two-digit tooth numbers: one or several, separated by commas or spaces; Arabic-Indic digits accepted.
abstract final class ToothNumbers {
  static final _tooth = RegExp(r'^([1-4][1-8]|[5-8][1-5])$');

  /// `36, 37` from «٣٦ ٣٧» or `36,37`; null when any number isn't a valid FDI tooth.
  static String? normalise(String input) {
    final latin = input.replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x0660}');
    final parts = latin.split(RegExp(r'[\s,،]+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty || parts.any((p) => !_tooth.hasMatch(p))) return null;
    final out = parts.join(', ');
    return out.length > WizardState.maxToothLength ? null : out;
  }

  /// The valid FDI numbers in [input], ignoring anything else: what the tooth chart opens with.
  static Set<int> parse(String input) {
    final latin = input.replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x0660}');
    return {
      for (final p in latin.split(RegExp(r'[\s,،]+')))
        if (_tooth.hasMatch(p)) int.parse(p),
    };
  }

  /// FDI order: by quadrant (1–4 permanent, then 5–8 primary), then by tooth from the midline.
  static List<int> sorted(Iterable<int> teeth) => teeth.toSet().toList()..sort((a, b) => a ~/ 10 != b ~/ 10 ? a ~/ 10 - b ~/ 10 : a % 10 - b % 10);

  /// `11, 12, 21` in FDI order; empty for no teeth.
  static String format(Iterable<int> teeth) => sorted(teeth).join(', ');
}

@freezed
abstract class WizardState with _$WizardState {
  const factory WizardState({
    @Default(WizardStep.patient) WizardStep step,
    Patient? patient,
    @Default('manual') String identitySource,
    String? ocrJobId,

    /// «تم التحقق من وثيقة الهوية», ticked in the patient step (§9.2).
    @Default(false) bool idDocumentChecked,
    @Default(ConsentKind.treatment) ConsentKind kind,
    TemplateSummary? generalTemplate,

    /// The answers to the chosen general template's form fields, by field key (type step).
    @Default(<String, FieldAnswer>{}) Map<String, FieldAnswer> generalAnswers,
    String? specialtyId,
    @Default(<WizardProcedure>[]) List<WizardProcedure> procedures,

    /// The doctor's answers; null until they touch the switch, so the suggestion from the procedures applies.
    bool? localAnaesthesiaChoice,
    bool? radiographyChoice,
    @Default(false) bool gaPlanned,
    @Default(false) bool isMinor,

    /// «القسم / الوحدة / Dept.» of the form's header, as typed (review step); optional, for any kind.
    @Default('') String department,

    /// Null until chosen: then the device's default (side by side on a tablet, sequential on a phone).
    LanguageLayout? layout,
    @Default(LanguageLayout.sequential) LanguageLayout defaultLayout,

    /// Steps the user tried to leave: their problems are shown from then on.
    @Default(<WizardStep>{}) Set<WizardStep> attempted,
    @Default(false) bool submitting,
    Object? error,

    /// Sent as `Idempotency-Key`; renewed whenever the content changes, so a retry of the same request is replayed.
    required String idempotencyKey,

    /// «إقرار مُصحّح» (§12.3): the signed consent this one corrects. The patient is that consent's and can't change;
    /// the record is created with `POST /dc/consents/{id}/correction`.
    String? correctionOf,
  }) = _WizardState;

  const WizardState._();

  static const maxProcedures = 10;

  /// `placeholders.area` takes up to 40 characters; `placeholders.tooth` up to 220, room for every tooth of both
  /// dentitions (52 numbers of two digits, `, ` between them).
  static const maxPlaceholderLength = 40;
  static const maxAreaLength = maxPlaceholderLength;
  static const maxToothLength = 220;

  /// `department` takes up to 60 characters.
  static const maxDepartmentLength = 60;

  List<WizardStep> get steps => kind == ConsentKind.general ? WizardStep.values.where((s) => s != WizardStep.procedures).toList() : WizardStep.values;

  int get stepIndex => steps.indexOf(step);

  bool get isFirst => stepIndex <= 0;

  bool get isLast => step == WizardStep.review;

  /// Any chosen procedure has LA by default: the switch starts on (the doctor decides).
  bool get localAnaesthesiaSuggested => procedures.any((p) => p.procedure.localAnaesthesiaDefault);

  bool get radiographySuggested => procedures.any((p) => p.procedure.radiographyDefault);

  bool get localAnaesthesia => localAnaesthesiaChoice ?? localAnaesthesiaSuggested;

  bool get radiography => radiographyChoice ?? radiographySuggested;

  LanguageLayout get effectiveLayout => layout ?? defaultLayout;

  bool isChosen(String procedureId) => procedures.any((p) => p.procedure.id == procedureId);

  /// The chosen general template's form fields (`@field`), in order; none for a treatment consent.
  List<TemplateField> get generalFields => kind == ConsentKind.general ? generalTemplate?.fields ?? const [] : const [];

  FieldAnswer generalAnswerOf(String key) => generalAnswers[key] ?? const FieldAnswer();

  /// The general template's required fields still without an answer.
  List<TemplateField> get generalMissingRequired => [
    for (final f in generalFields)
      if (f.isRequired && !generalAnswerOf(f.key).isAnswered(f)) f,
  ];

  /// `fields` of the request for a general consent: the answered fields only.
  Map<String, Object?> get generalFieldsJson => {for (final f in generalFields) f.key: ?generalAnswerOf(f.key).toJson(f)};

  /// What blocks leaving [s].
  List<WizardIssue> issues(WizardStep s) => switch (s) {
    WizardStep.patient => [if (patient == null) WizardIssue.noPatient],
    WizardStep.type => [
      if (kind == ConsentKind.general && generalTemplate == null) WizardIssue.noGeneralTemplate,
      if (generalMissingRequired.isNotEmpty) WizardIssue.generalRequiredField,
    ],
    WizardStep.procedures =>
      kind == ConsentKind.general
          ? const []
          : [
              if (procedures.isEmpty) WizardIssue.noProcedures,
              if (procedures.length > maxProcedures) WizardIssue.tooManyProcedures,
              if (procedures.any((p) => !p.toothValid)) WizardIssue.invalidTooth,
              if (procedures.any((p) => !p.areaValid)) WizardIssue.areaTooLong,
              if (procedures.any((p) => p.missingRequired.isNotEmpty)) WizardIssue.requiredField,
            ],
    WizardStep.questions || WizardStep.layout || WizardStep.review => const [],
  };

  bool isValid(WizardStep s) => issues(s).isEmpty;

  /// Every step up to [s] (excluded) is valid, so [s] may be opened.
  bool canOpen(WizardStep s) => steps.takeWhile((x) => x != s).every(isValid);

  bool get complete => steps.every(isValid);

  /// The body of `POST /dc/consents`, in the doctor's order.
  NewConsent toRequest() => NewConsent(
    patientId: patient!.id,
    kind: kind,
    generalTemplateId: kind == ConsentKind.general ? generalTemplate?.id : null,
    procedures: kind == ConsentKind.treatment
        ? [for (final p in procedures) NewConsentProcedure(procedureId: p.procedure.id, placeholders: p.placeholders, fields: p.fieldsJson)]
        : const [],
    localAnaesthesia: localAnaesthesia,
    radiography: radiography,
    // A GA record hangs off a treatment record: `ga_planned` is only accepted with `kind = treatment`.
    gaPlanned: kind == ConsentKind.treatment && gaPlanned,
    isMinor: isMinor,
    languageLayout: effectiveLayout,
    identitySource: identitySource,
    ocrJobId: identitySource == 'ocr' ? ocrJobId : null,
    idDocumentChecked: idDocumentChecked,
    department: department.trim().isEmpty ? null : department.trim().replaceAll(RegExp(r'\s+'), ' '),
    fields: kind == ConsentKind.general ? generalFieldsJson : const {},
  );
}

/// A random version-4 UUID for `Idempotency-Key`.
String newIdempotencyKey([Random? random]) {
  final r = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => r.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
