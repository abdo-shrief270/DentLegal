import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/customization_models.dart';
import '../customize_providers.dart';

/// The modes a doctor can save a revision in (§10), in the order offered.
const saveModes = [CustomizationMode.additionalText, CustomizationMode.advanced, CustomizationMode.savedVersion];

String saveModeTitle(AppLocalizations l10n, CustomizationMode mode) => switch (mode) {
  CustomizationMode.additionalText => l10n.searchModeA,
  CustomizationMode.advanced => l10n.searchModeB,
  _ => l10n.searchModeC,
};

String saveModeDescription(AppLocalizations l10n, CustomizationMode mode) => switch (mode) {
  CustomizationMode.additionalText => l10n.searchModeADesc,
  CustomizationMode.advanced => l10n.searchModeBDesc,
  _ => l10n.searchModeCDesc,
};

IconData saveModeIcon(CustomizationMode mode) => switch (mode) {
  CustomizationMode.additionalText => LucideIcons.listPlus,
  CustomizationMode.advanced => LucideIcons.pencilLine,
  _ => LucideIcons.userCheck,
};

/// «نوع الحفظ: …» in the save bar; a tap opens the choice.
class SaveModeField extends ConsumerWidget {
  const SaveModeField({super.key, required this.consentId});

  final String consentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(customizeEditorProvider(consentId));
    final mode = state.effectiveSaveMode;
    final VoidCallback? open = state.saving ? null : () => showSaveModeSheet(context, consentId);
    // One node for screen readers, which also carries the tap (the excluded InkWell's would be lost).
    return Semantics(
      button: true,
      label: '${l10n.searchModeLabel}: ${saveModeTitle(l10n, mode)}',
      excludeSemantics: true,
      onTap: open,
      child: InkWell(
        key: const Key('custom-save-mode'),
        borderRadius: BorderRadius.circular(10),
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Row(
            children: [
              Icon(saveModeIcon(mode), size: 16, color: BrandColors.primary),
              const SizedBox(width: 6),
              Text('${l10n.searchModeLabel}: ', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
              Flexible(
                child: Text(
                  saveModeTitle(l10n, mode),
                  key: Key('custom-save-mode-${mode.code}'),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: BrandColors.primary, fontWeight: FontWeight.w700),
                ),
              ),
              Icon(LucideIcons.chevronDown, size: 16, color: BrandColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

/// «كيف تُحفظ هذه التعديلات؟»: the three modes with what each means. Mode A is offered only while the changes are
/// additions.
Future<void> showSaveModeSheet(BuildContext context, String consentId) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  useSafeArea: true,
  isScrollControlled: true,
  builder: (context) => Consumer(
    builder: (context, ref, _) {
      final l10n = AppLocalizations.of(context);
      final state = ref.watch(customizeEditorProvider(consentId));
      final editor = ref.read(customizeEditorProvider(consentId).notifier);
      return SingleChildScrollView(
        key: const Key('custom-save-mode-sheet'),
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: RadioGroup<CustomizationMode>(
          groupValue: state.effectiveSaveMode,
          onChanged: (m) {
            if (m == null) return;
            editor.setSaveMode(m);
            Navigator.pop(context);
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(l10n.searchModeSheetTitle, style: Theme.of(context).textTheme.titleLarge),
              ),
              for (final m in saveModes)
                RadioListTile<CustomizationMode>(
                  key: Key('custom-save-mode-option-${m.code}'),
                  value: m,
                  enabled: m != CustomizationMode.additionalText || state.additionsOnly,
                  secondary: Icon(saveModeIcon(m), color: BrandColors.primary),
                  title: Text(saveModeTitle(l10n, m), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    m == CustomizationMode.additionalText && !state.additionsOnly ? l10n.searchModeANotAllowed : saveModeDescription(l10n, m),
                    style: TextStyle(color: m == CustomizationMode.additionalText && !state.additionsOnly ? AppColors.amberInk : AppColors.muted),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  ),
);
