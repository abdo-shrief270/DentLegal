import 'package:dl_core/theme/app_colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/wizard_state.dart';

String wizardStepLabel(AppLocalizations l10n, WizardStep step) => switch (step) {
  WizardStep.patient => l10n.wizardStepPatient,
  WizardStep.type => l10n.wizardStepType,
  WizardStep.procedures => l10n.wizardStepProcedures,
  WizardStep.questions => l10n.wizardStepQuestions,
  WizardStep.layout => l10n.wizardStepLayout,
  WizardStep.review => l10n.wizardStepReview,
};

IconData wizardStepIcon(WizardStep step) => switch (step) {
  WizardStep.patient => LucideIcons.user,
  WizardStep.type => LucideIcons.fileText,
  WizardStep.procedures => LucideIcons.clipboardList,
  WizardStep.questions => LucideIcons.listChecks,
  WizardStep.layout => LucideIcons.columns2,
  WizardStep.review => LucideIcons.eye,
};

String wizardIssueText(AppLocalizations l10n, WizardIssue issue) => switch (issue) {
  WizardIssue.noPatient => l10n.wizardIssueNoPatient,
  WizardIssue.noGeneralTemplate => l10n.wizardIssueNoGeneralTemplate,
  WizardIssue.generalRequiredField => l10n.wizardIssueGeneralRequiredField,
  WizardIssue.noProcedures => l10n.wizardIssueNoProcedures,
  WizardIssue.tooManyProcedures => l10n.wizardMaxReached,
  WizardIssue.invalidTooth => l10n.wizardIssueInvalidTooth,
  WizardIssue.areaTooLong => l10n.wizardAreaTooLong,
  WizardIssue.requiredField => l10n.wizardIssueRequiredField,
};

/// The title and introduction of a step.
class StepHeader extends StatelessWidget {
  const StepHeader({super.key, required this.title, this.intro});

  final String title;
  final String? intro;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        if (intro != null) ...[const SizedBox(height: 4), Text(intro!, style: TextStyle(color: AppColors.muted, height: 1.45))],
      ],
    ),
  );
}

/// The problems that stop a step, once the user tried to leave it.
class StepIssues extends StatelessWidget {
  const StepIssues({super.key, required this.issues});

  final List<WizardIssue> issues;

  @override
  Widget build(BuildContext context) {
    if (issues.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Container(
      key: const Key('wizard-issues'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.red50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.redLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final issue in issues)
            Row(
              children: [
                Icon(LucideIcons.circleAlert, size: 18, color: AppColors.red600),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    wizardIssueText(l10n, issue),
                    key: Key('wizard-issue-${issue.name}'),
                    style: TextStyle(color: AppColors.red600),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A selectable card with an icon, a title and a description (radio behaviour).
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    required this.selected,
    required this.onTap,
    this.trailing,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final String? body;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final color = selected ? BrandColors.primary : AppColors.line;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? BrandColors.soft : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color, width: selected ? 1.8 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(icon, color: selected ? BrandColors.primary : AppColors.ink2),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      if (body != null) ...[const SizedBox(height: 2), Text(body!, style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.4))],
                      ?trailing,
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(selected ? LucideIcons.circleCheck : LucideIcons.circle, color: selected ? BrandColors.primary : AppColors.faint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A note in a soft box (an explanation, not an error).
class InfoNote extends StatelessWidget {
  const InfoNote({super.key, required this.text, this.icon = LucideIcons.info});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.blue50,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.blueLine),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.blue600),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: TextStyle(fontSize: 13, color: AppColors.ink2, height: 1.45)),
        ),
      ],
    ),
  );
}
