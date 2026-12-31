import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../consents/domain/consent_models.dart';
import '../../consents/presentation/consent_errors.dart';
import '../../consents/presentation/consent_providers.dart';
import '../../lifecycle/presentation/lifecycle_providers.dart';
import '../../library/domain/library_models.dart';
import '../../patients/domain/patient.dart';
import '../domain/wizard_state.dart';

part 'wizard_controller.g.dart';

/// The «إقرار جديد» wizard: its answers survive going back and forth between steps (and to the add-patient screen),
/// each step is checked before the next opens, and the last one creates the record (`POST /dc/consents`). Gone
/// when the wizard closes: nothing about the patient stays on the device.
@riverpod
class NewConsentWizard extends _$NewConsentWizard {
  @override
  WizardState build() => WizardState(idempotencyKey: newIdempotencyKey());

  /// A change to the content: a new idempotency key, and any earlier error is cleared.
  void _edit(WizardState Function(WizardState s) change) {
    state = change(state).copyWith(idempotencyKey: newIdempotencyKey(), error: null);
  }

  void selectPatient(Patient patient, {String identitySource = 'manual', String? ocrJobId, bool idDocumentChecked = false}) => _edit(
    (s) =>
        s.copyWith(patient: patient, identitySource: identitySource, ocrJobId: identitySource == 'ocr' ? ocrJobId : null, idDocumentChecked: idDocumentChecked),
  );

  /// A corrected consent (§12.3) of [consent]: the same patient, kind, procedures (with their teeth and areas),
  /// answers and layout, ready to change. A general consent keeps its template and the answers to its fields when the
  /// server says which it was (`general_template`); otherwise the template is chosen again. Opens on the type step.
  void startCorrection(Consent consent, Patient patient) {
    final general = consent.summary.kind == ConsentKind.general;
    final template = general ? consent.generalTemplate : null;
    state = WizardState(
      idempotencyKey: newIdempotencyKey(),
      correctionOf: consent.id,
      patient: patient,
      identitySource: 'manual',
      kind: general ? ConsentKind.general : ConsentKind.treatment,
      // The fields as the doctor filled them, against the definitions of the version they were filled on.
      generalTemplate: template,
      generalAnswers: {
        if (template != null)
          for (final f in template.fields)
            if (consent.fields.containsKey(f.key)) f.key: FieldAnswer.fromJson(f, consent.fields[f.key]),
      },
      procedures: [
        if (!general)
          for (final p in consent.procedures)
            WizardProcedure(
              procedure: Procedure(
                id: p.procedureId,
                specialtyId: '',
                code: p.code,
                nameAr: p.nameAr,
                nameEn: p.nameEn,
                templateId: p.templateId,
                fields: p.templateFields,
              ),
              tooth: p.placeholders.tooth ?? '',
              area: p.placeholders.area ?? '',
              // The form fields as the doctor filled them, against the definitions of the version they were filled on.
              answers: {
                for (final f in p.templateFields)
                  if (p.fields.containsKey(f.key)) f.key: FieldAnswer.fromJson(f, p.fields[f.key]),
              },
            ),
      ],
      localAnaesthesiaChoice: consent.localAnaesthesia,
      radiographyChoice: consent.radiography,
      gaPlanned: consent.gaPlanned,
      isMinor: consent.isMinor,
      layout: consent.languageLayout,
      department: consent.department ?? '',
      step: WizardStep.type,
    );
  }

  /// A corrected consent keeps its patient.
  void clearPatient() {
    if (state.correctionOf != null) return;
    _edit((s) => s.copyWith(patient: null, identitySource: 'manual', ocrJobId: null, idDocumentChecked: false));
  }

  /// «تم التحقق من وثيقة الهوية» in the patient step.
  void setIdDocumentChecked(bool value) => _edit((s) => s.copyWith(idDocumentChecked: value));

  void setKind(ConsentKind kind) => _edit((s) => s.copyWith(kind: kind));

  /// Another template starts with no answers; choosing the same one again keeps them.
  void setGeneralTemplate(TemplateSummary template) =>
      _edit((s) => s.copyWith(generalTemplate: template, generalAnswers: s.generalTemplate?.id == template.id ? s.generalAnswers : const {}));

  /// The specialty whose procedures are listed. Chosen procedures stay chosen when it changes.
  void setSpecialty(String specialtyId) => state = state.copyWith(specialtyId: specialtyId);

  /// Adds or removes [procedure]; at most [WizardState.maxProcedures]. False when the limit stopped it.
  bool toggleProcedure(Procedure procedure) {
    if (state.isChosen(procedure.id)) {
      removeProcedure(procedure.id);
      return true;
    }
    if (state.procedures.length >= WizardState.maxProcedures) return false;
    _edit(
      (s) => s.copyWith(
        procedures: [
          ...s.procedures,
          WizardProcedure(procedure: procedure),
        ],
      ),
    );
    return true;
  }

  void removeProcedure(String procedureId) => _edit((s) => s.copyWith(procedures: [...s.procedures.where((p) => p.procedure.id != procedureId)]));

  /// Moves a procedure from [oldIndex] to its final place [newIndex]. The order is the document's order (plan §6.3).
  void moveProcedure(int oldIndex, int newIndex) {
    final list = [...state.procedures];
    if (oldIndex < 0 || oldIndex >= list.length) return;
    final target = newIndex.clamp(0, list.length - 1);
    if (target == oldIndex) return;
    final item = list.removeAt(oldIndex);
    list.insert(target, item);
    _edit((s) => s.copyWith(procedures: list));
  }

  void setTooth(String procedureId, String value) => _updateProcedure(procedureId, (p) => p.copyWith(tooth: value));

  void setArea(String procedureId, String value) => _updateProcedure(procedureId, (p) => p.copyWith(area: value));

  /// A checkboxes field: ticks or unticks [option]. Here and below, a null [procedureId] is the general consent's own
  /// template.
  void toggleFieldOption(String? procedureId, String fieldKey, String option) => _updateAnswer(
    procedureId,
    fieldKey,
    (a) => a.copyWith(options: a.options.contains(option) ? [...a.options.where((o) => o != option)] : [...a.options, option]),
  );

  /// A choice field: [option] becomes the one chosen (and «Other» is off); null clears it.
  void chooseFieldOption(String? procedureId, String fieldKey, String? option) =>
      _updateAnswer(procedureId, fieldKey, (a) => a.copyWith(options: [?option], otherChosen: false));

  /// «Other» on or off. On a choice field it replaces the chosen option.
  void setFieldOtherChosen(String? procedureId, String fieldKey, bool chosen, {required bool single}) =>
      _updateAnswer(procedureId, fieldKey, (a) => a.copyWith(otherChosen: chosen, options: single && chosen ? const [] : a.options));

  void setFieldOther(String? procedureId, String fieldKey, String value) => _updateAnswer(procedureId, fieldKey, (a) => a.copyWith(other: value));

  void setFieldText(String? procedureId, String fieldKey, String value) => _updateAnswer(procedureId, fieldKey, (a) => a.copyWith(text: value));

  void _updateAnswer(String? procedureId, String fieldKey, FieldAnswer Function(FieldAnswer a) change) => procedureId == null
      ? _edit((s) => s.copyWith(generalAnswers: {...s.generalAnswers, fieldKey: change(s.generalAnswerOf(fieldKey))}))
      : _updateProcedure(procedureId, (p) => p.copyWith(answers: {...p.answers, fieldKey: change(p.answerOf(fieldKey))}));

  void _updateProcedure(String id, WizardProcedure Function(WizardProcedure p) change) =>
      _edit((s) => s.copyWith(procedures: [for (final p in s.procedures) p.procedure.id == id ? change(p) : p]));

  void setLocalAnaesthesia(bool value) => _edit((s) => s.copyWith(localAnaesthesiaChoice: value));

  void setRadiography(bool value) => _edit((s) => s.copyWith(radiographyChoice: value));

  void setGaPlanned(bool value) => _edit((s) => s.copyWith(gaPlanned: value));

  void setMinor(bool value) => _edit((s) => s.copyWith(isMinor: value));

  /// «القسم / الوحدة» in the review step.
  void setDepartment(String value) => _edit((s) => s.copyWith(department: value));

  void setLayout(LanguageLayout layout) => _edit((s) => s.copyWith(layout: layout));

  /// The device's default layout, used until the user chooses: side by side on a tablet, sequential on a phone.
  void setDefaultLayout({required bool wide}) {
    final layout = wide ? LanguageLayout.sideBySide : LanguageLayout.sequential;
    if (state.defaultLayout != layout) state = state.copyWith(defaultLayout: layout);
  }

  /// To the next step when this one is valid; else its problems are shown. True when it moved.
  bool next() {
    final s = state;
    if (!s.isValid(s.step)) {
      state = s.copyWith(attempted: {...s.attempted, s.step});
      return false;
    }
    if (s.isLast) return false;
    state = s.copyWith(step: s.steps[s.stepIndex + 1], attempted: {...s.attempted, s.step});
    return true;
  }

  /// To the previous step. False on the first one (the wizard closes).
  bool back() {
    if (state.isFirst) return false;
    state = state.copyWith(step: state.steps[state.stepIndex - 1]);
    return true;
  }

  /// Opens [step] directly (the tablet's step list, «edit» on the review) when every step before it is valid.
  bool goTo(WizardStep step) {
    if (!state.steps.contains(step) || !state.canOpen(step)) return false;
    state = state.copyWith(step: step);
    return true;
  }

  /// `POST /dc/consents`. The created record, or null with [WizardState.error] set. A `template_not_published` sends
  /// the user back to the procedures step, where the procedure is marked.
  Future<Consent?> submit() async {
    final s = state;
    if (s.submitting) return null;
    final invalid = s.steps.where((x) => !s.isValid(x)).firstOrNull;
    if (invalid != null) {
      state = s.copyWith(step: invalid, attempted: {...s.attempted, invalid});
      return null;
    }
    state = s.copyWith(submitting: true, error: null);
    try {
      final correctionOf = s.correctionOf;
      final created = correctionOf == null
          ? await ref.read(consentRepositoryProvider).create(s.toRequest(), idempotencyKey: s.idempotencyKey)
          : await ref.read(lifecycleRepositoryProvider).correction(correctionOf, s.toRequest(), idempotencyKey: s.idempotencyKey);
      if (!ref.mounted) return created;
      ref.invalidate(consentListProvider);
      if (correctionOf != null) ref.invalidate(consentDetailProvider(correctionOf));
      state = state.copyWith(submitting: false);
      return created;
    } on Object catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(submitting: false, error: e);
      return null;
    }
  }

  /// From the error banner: back to the procedure the server refused.
  void showUnpublishedProcedure() {
    final error = state.error;
    if (error == null || state.kind != ConsentKind.treatment) return;
    if (unpublishedProcedureId(error) == null && notSelectableProcedureIndex(error) == null) return;
    state = state.copyWith(step: WizardStep.procedures);
  }
}
