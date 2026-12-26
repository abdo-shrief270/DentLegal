import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../consents/domain/consent_models.dart';
import '../../../consents/presentation/consent_errors.dart';
import '../../../library/presentation/library_providers.dart';
import '../wizard_controller.dart';
import '../widgets/procedure_fields.dart';
import '../widgets/wizard_widgets.dart';

/// Step 2: a treatment consent (the default) or a general consent from a `kind=general` template.
class TypeStep extends ConsumerWidget {
  const TypeStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(newConsentWizardProvider);
    final wizard = ref.read(newConsentWizardProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHeader(title: l10n.wizardTypeTitle),
        if (state.attempted.contains(state.step)) StepIssues(issues: state.issues(state.step)),
        ChoiceCard(
          key: const Key('wizard-type-treatment'),
          icon: LucideIcons.clipboardList,
          title: l10n.wizardTypeTreatment,
          body: l10n.wizardTypeTreatmentBody,
          selected: state.kind == ConsentKind.treatment,
          onTap: () => wizard.setKind(ConsentKind.treatment),
        ),
        const SizedBox(height: 10),
        ChoiceCard(
          key: const Key('wizard-type-general'),
          icon: LucideIcons.fileText,
          title: l10n.wizardTypeGeneral,
          body: l10n.wizardTypeGeneralBody,
          selected: state.kind == ConsentKind.general,
          onTap: () => wizard.setKind(ConsentKind.general),
        ),
        if (state.kind == ConsentKind.general) ...[
          const SizedBox(height: 18),
          const _GeneralTemplates(),
          // The chosen template's own boxes (e.g. the permitted uses of a photography consent).
          GeneralFieldsEditor(showErrors: state.attempted.contains(state.step)),
        ],
      ],
    );
  }
}

class _GeneralTemplates extends ConsumerWidget {
  const _GeneralTemplates();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final state = ref.watch(newConsentWizardProvider);
    final wizard = ref.read(newConsentWizardProvider.notifier);
    final value = ref.watch(generalTemplatesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.wizardGeneralPick, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        switch (value) {
          AsyncValue(value: final all?, isLoading: false) => () {
            final general = all.where((t) => t.kind == 'general').toList();
            if (general.isEmpty) return InfoNote(key: const Key('wizard-general-none'), text: l10n.wizardGeneralNone);
            return Column(
              children: [
                for (final t in general) ...[
                  ChoiceCard(
                    key: Key('wizard-general-${t.id}'),
                    icon: LucideIcons.fileText,
                    title: t.title(lang),
                    body: t.title(lang == 'ar' ? 'en' : 'ar'),
                    selected: state.generalTemplate?.id == t.id,
                    onTap: () => wizard.setGeneralTemplate(t),
                    trailing: t.isDraft
                        ? Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: ToneBadge(l10n.libraryDraft, tone: Tone.amber, icon: LucideIcons.flaskConical),
                          )
                        : null,
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            );
          }(),
          AsyncValue(:final error?, isLoading: false) => Row(
            children: [
              Expanded(
                child: Text(consentErrorMessage(l10n, error), style: TextStyle(color: AppColors.red600)),
              ),
              TextButton(onPressed: () => ref.invalidate(generalTemplatesProvider), child: Text(l10n.retry)),
            ],
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ],
    );
  }
}
