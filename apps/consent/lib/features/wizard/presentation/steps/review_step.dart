import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../consents/domain/consent_models.dart';
import '../../../consents/presentation/consent_errors.dart';
import '../../../consents/presentation/widgets/consent_ui.dart';
import '../../domain/wizard_state.dart';
import '../wizard_controller.dart';
import '../widgets/wizard_widgets.dart';
import 'patient_step.dart';

/// Step 6: everything chosen, with «تعديل» back to each step, then «إنشاء الإقرار».
class ReviewStep extends ConsumerWidget {
  const ReviewStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final state = ref.watch(newConsentWizardProvider);
    String yesNo(bool v) => v ? l10n.wizardYes : l10n.wizardNo;
    return Column(
      key: const Key('wizard-review'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHeader(title: l10n.wizardReviewTitle, intro: l10n.wizardReviewIntro),
        if (state.error != null) ...[const WizardErrorBanner(), const SizedBox(height: 12)],
        _Section(
          title: l10n.wizardStepPatient,
          step: WizardStep.patient,
          child: state.patient == null ? Text(l10n.wizardIssueNoPatient) : SelectedPatientCard(patient: state.patient!, identitySource: state.identitySource),
        ),
        // «القسم / الوحدة» of the form's header: optional, for a treatment or a general consent alike.
        const _DepartmentCard(),
        _Section(
          title: l10n.wizardStepType,
          step: WizardStep.type,
          child: _Line(
            icon: state.kind == ConsentKind.general ? LucideIcons.fileText : LucideIcons.clipboardList,
            text: state.kind == ConsentKind.general ? '${l10n.wizardTypeGeneral} · ${state.generalTemplate?.title(lang) ?? ''}' : l10n.wizardTypeTreatment,
          ),
        ),
        if (state.kind == ConsentKind.treatment)
          _Section(
            title: l10n.wizardStepProcedures,
            step: WizardStep.procedures,
            child: Column(
              key: const Key('wizard-review-procedures'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, p) in state.procedures.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 11,
                          backgroundColor: BrandColors.soft,
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: BrandColors.primary),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                p.procedure.name(lang),
                                key: Key('wizard-review-procedure-$i'),
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              if (p.placeholders.tooth != null)
                                ToneBadge(l10n.consentTooth(ltr(p.placeholders.tooth!)), tone: Tone.blue, icon: LucideIcons.hash),
                              if (p.placeholders.area != null) ToneBadge(l10n.consentArea(p.placeholders.area!), tone: Tone.teal, icon: LucideIcons.mapPin),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        _Section(
          title: l10n.wizardStepQuestions,
          step: WizardStep.questions,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Answer(key: const Key('wizard-review-la'), icon: LucideIcons.syringe, label: l10n.wizardQuestionLa, value: yesNo(state.localAnaesthesia)),
              _Answer(key: const Key('wizard-review-rad'), icon: LucideIcons.scan, label: l10n.wizardQuestionRad, value: yesNo(state.radiography)),
              if (state.kind == ConsentKind.treatment)
                _Answer(key: const Key('wizard-review-ga'), icon: LucideIcons.bedDouble, label: l10n.wizardQuestionGa, value: yesNo(state.gaPlanned)),
              _Answer(key: const Key('wizard-review-minor'), icon: LucideIcons.baby, label: l10n.wizardQuestionMinor, value: yesNo(state.isMinor)),
            ],
          ),
        ),
        _Section(
          title: l10n.wizardStepLayout,
          step: WizardStep.layout,
          child: _Line(
            icon: state.effectiveLayout == LanguageLayout.sideBySide ? LucideIcons.columns2 : LucideIcons.rows2,
            text: layoutLabel(l10n, state.effectiveLayout),
          ),
        ),
        if (state.kind == ConsentKind.treatment && state.gaPlanned)
          InfoNote(key: const Key('wizard-review-ga-notice'), text: l10n.wizardReviewGaNotice, icon: LucideIcons.bedDouble),
        if (state.isMinor) ...[const SizedBox(height: 8), InfoNote(text: l10n.wizardQuestionMinorBody, icon: LucideIcons.baby)],
      ],
    );
  }
}

/// Why creating failed, in the app's language; for an unpublished template, which procedure and a way back to it.
class WizardErrorBanner extends ConsumerWidget {
  const WizardErrorBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final state = ref.watch(newConsentWizardProvider);
    final error = state.error;
    if (error == null) return const SizedBox.shrink();
    final unpublished = unpublishedProcedureId(error);
    final notSelectable = notSelectableProcedureIndex(error);
    final name = notSelectable != null && notSelectable < state.procedures.length
        ? state.procedures[notSelectable].procedure.name(lang)
        : state.procedures.where((p) => p.procedure.id == unpublished).firstOrNull?.procedure.name(lang);
    return Container(
      key: Key('wizard-error-${consentErrorKind(error).name}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.red50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.redLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(consentErrorKind(error) == ConsentErrorKind.offline ? LucideIcons.wifiOff : LucideIcons.circleAlert, color: AppColors.red600, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  consentErrorMessage(l10n, error, procedureName: name),
                  style: TextStyle(color: AppColors.red600),
                ),
              ),
            ],
          ),
          if ((unpublished != null || notSelectable != null) && state.kind == ConsentKind.treatment)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                key: const Key('wizard-show-procedure'),
                onPressed: ref.read(newConsentWizardProvider.notifier).showUnpublishedProcedure,
                icon: const Icon(LucideIcons.clipboardList, size: 16),
                label: Text(l10n.wizardShowProcedure),
              ),
            ),
        ],
      ),
    );
  }
}

class _Section extends ConsumerWidget {
  const _Section({required this.title, required this.step, required this.child});

  final String title;
  final WizardStep step;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(wizardStepIcon(step), size: 17, color: BrandColors.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink2),
                  ),
                ),
                TextButton(
                  key: Key('wizard-edit-${step.name}'),
                  onPressed: () => ref.read(newConsentWizardProvider.notifier).goTo(step),
                  child: Text(l10n.wizardEdit),
                ),
              ],
            ),
            child,
          ],
        ),
      ),
    );
  }
}

/// «القسم / الوحدة / Dept.»: free text of up to 60 characters, printed in the document header and the PDF.
class _DepartmentCard extends ConsumerStatefulWidget {
  const _DepartmentCard();

  @override
  ConsumerState<_DepartmentCard> createState() => _DepartmentCardState();
}

class _DepartmentCardState extends ConsumerState<_DepartmentCard> {
  late final _text = TextEditingController(text: ref.read(newConsentWizardProvider).department);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final busy = ref.watch(newConsentWizardProvider.select((s) => s.submitting));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: TextField(
          key: const Key('wizard-department'),
          controller: _text,
          enabled: !busy,
          maxLength: WizardState.maxDepartmentLength,
          textInputAction: TextInputAction.done,
          onChanged: ref.read(newConsentWizardProvider.notifier).setDepartment,
          decoration: InputDecoration(
            labelText: l10n.wizardDepartmentLabel,
            hintText: l10n.wizardDepartmentHint,
            helperText: l10n.wizardDepartmentHelper,
            prefixIcon: const Icon(LucideIcons.building2, size: 20),
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: AppColors.ink2),
      const SizedBox(width: 8),
      Expanded(
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    ],
  );
}

class _Answer extends StatelessWidget {
  const _Answer({super.key, required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Icon(icon, size: 17, color: AppColors.ink2),
        const SizedBox(width: 8),
        Expanded(child: Text(label)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
      ],
    ),
  );
}
