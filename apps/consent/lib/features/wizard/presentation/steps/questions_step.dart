import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../consents/domain/consent_models.dart';
import '../wizard_controller.dart';
import '../widgets/wizard_widgets.dart';

/// Step 4: local anaesthesia and radiography (pre-ticked when any chosen procedure has them by default; the doctor
/// decides), general anaesthesia (a separate linked consent) and a minor patient (the guardian signs).
class QuestionsStep extends ConsumerWidget {
  const QuestionsStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(newConsentWizardProvider);
    final wizard = ref.read(newConsentWizardProvider.notifier);
    final treatment = state.kind == ConsentKind.treatment;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHeader(title: l10n.wizardQuestionsTitle),
        InfoNote(text: l10n.wizardQuestionsNote, icon: LucideIcons.stethoscope),
        const SizedBox(height: 12),
        _Question(
          key: const Key('wizard-q-la'),
          icon: LucideIcons.syringe,
          color: AppColors.violet600,
          title: l10n.wizardQuestionLa,
          body: l10n.wizardQuestionLaBody,
          suggestion: treatment ? (state.localAnaesthesiaSuggested ? l10n.wizardSuggestedYes : l10n.wizardSuggestedNo) : null,
          value: state.localAnaesthesia,
          onChanged: wizard.setLocalAnaesthesia,
        ),
        _Question(
          key: const Key('wizard-q-rad'),
          icon: LucideIcons.scan,
          color: AppColors.teal700,
          title: l10n.wizardQuestionRad,
          body: l10n.wizardQuestionRadBody,
          suggestion: treatment ? (state.radiographySuggested ? l10n.wizardSuggestedYes : l10n.wizardSuggestedNo) : null,
          value: state.radiography,
          onChanged: wizard.setRadiography,
        ),
        if (treatment)
          _Question(
            key: const Key('wizard-q-ga'),
            icon: LucideIcons.bedDouble,
            color: AppColors.red600,
            title: l10n.wizardQuestionGa,
            body: l10n.wizardQuestionGaBody,
            value: state.gaPlanned,
            onChanged: wizard.setGaPlanned,
          ),
        _Question(
          key: const Key('wizard-q-minor'),
          icon: LucideIcons.baby,
          color: AppColors.gold600,
          title: l10n.wizardQuestionMinor,
          body: l10n.wizardQuestionMinorBody,
          value: state.isMinor,
          onChanged: wizard.setMinor,
        ),
      ],
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    this.suggestion,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final String? suggestion;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: value ? BrandColors.soft : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: value ? BrandColors.primary : AppColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onChanged(!value),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(icon, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      const SizedBox(height: 2),
                      Text(body, style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.45)),
                      if (suggestion != null) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            ToneBadge(suggestion!, tone: Tone.blue, icon: LucideIcons.sparkles),
                            ToneBadge(l10n.wizardDoctorDecides, tone: Tone.gray, icon: LucideIcons.stethoscope),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                Switch(value: value, onChanged: onChanged),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Step 5: both languages always; side by side (Arabic right, English left) or Arabic then English.
class LayoutStep extends ConsumerWidget {
  const LayoutStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(newConsentWizardProvider);
    final wizard = ref.read(newConsentWizardProvider.notifier);
    Widget defaultBadge(LanguageLayout layout) => state.defaultLayout == layout
        ? Padding(
            padding: const EdgeInsets.only(top: 6),
            child: ToneBadge(l10n.wizardLayoutDefault, tone: Tone.gray, icon: LucideIcons.monitorSmartphone),
          )
        : const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHeader(title: l10n.wizardLayoutTitle, intro: l10n.wizardLayoutIntro),
        ChoiceCard(
          key: const Key('wizard-layout-side_by_side'),
          icon: LucideIcons.columns2,
          title: l10n.wizardLayoutSideBySide,
          body: l10n.wizardLayoutSideBySideBody,
          selected: state.effectiveLayout == LanguageLayout.sideBySide,
          onTap: () => wizard.setLayout(LanguageLayout.sideBySide),
          trailing: defaultBadge(LanguageLayout.sideBySide),
        ),
        const SizedBox(height: 10),
        ChoiceCard(
          key: const Key('wizard-layout-sequential'),
          icon: LucideIcons.rows2,
          title: l10n.wizardLayoutSequential,
          body: l10n.wizardLayoutSequentialBody,
          selected: state.effectiveLayout == LanguageLayout.sequential,
          onTap: () => wizard.setLayout(LanguageLayout.sequential),
          trailing: defaultBadge(LanguageLayout.sequential),
        ),
      ],
    );
  }
}
