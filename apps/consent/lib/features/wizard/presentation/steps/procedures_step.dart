import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../consents/presentation/consent_errors.dart';
import '../../../library/domain/library_models.dart';
import '../../../library/presentation/library_providers.dart';
import '../../domain/wizard_state.dart';
import '../wizard_controller.dart';
import '../widgets/procedure_fields.dart';
import '../widgets/tooth_chart_sheet.dart';
import '../widgets/wizard_widgets.dart';

/// Step 3: a specialty, then its procedures (up to ten in all; the chosen ones stay when the specialty changes, so a
/// plan can span specialties), in an order the doctor sets, each with optional tooth and area blanks.
class ProceduresStep extends ConsumerWidget {
  const ProceduresStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(newConsentWizardProvider);
    final wizard = ref.read(newConsentWizardProvider.notifier);
    final unpublished = state.error == null ? null : unpublishedProcedureId(state.error!);
    final notSelectable = state.error == null ? null : notSelectableProcedureIndex(state.error!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHeader(title: l10n.wizardProceduresTitle, intro: l10n.wizardProceduresIntro),
        if (state.attempted.contains(state.step)) StepIssues(issues: state.issues(state.step)),
        if (state.procedures.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Text(l10n.wizardProceduresOrder, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ),
              ToneBadge(
                l10n.wizardProceduresCount(state.procedures.length, WizardState.maxProcedures),
                key: const Key('wizard-procedures-count'),
                tone: Tone.blue,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(l10n.wizardProceduresOrderHint, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
          const SizedBox(height: 8),
          ReorderableListView(
            key: const Key('wizard-chosen'),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: wizard.moveProcedure,
            children: [
              for (final (i, p) in state.procedures.indexed)
                _ChosenProcedure(
                  key: ValueKey('chosen-${p.procedure.id}'),
                  index: i,
                  count: state.procedures.length,
                  item: p,
                  unpublished: p.procedure.id == unpublished || i == notSelectable,
                  showErrors: state.attempted.contains(WizardStep.procedures),
                ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        Text(l10n.wizardSpecialty, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
        const SizedBox(height: 6),
        const _SpecialtyChips(),
        const SizedBox(height: 8),
        const _ProcedureOptions(),
      ],
    );
  }
}

class _SpecialtyChips extends ConsumerWidget {
  const _SpecialtyChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final selected = ref.watch(newConsentWizardProvider.select((s) => s.specialtyId));
    final value = ref.watch(specialtiesProvider);
    return switch (value) {
      AsyncValue(value: final list?, isLoading: false) => SizedBox(
        height: 44,
        child: SingleChildScrollView(
          key: const Key('wizard-specialties'),
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final s in list)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    key: Key('wizard-specialty-${s.id}'),
                    label: Text(s.name(lang)),
                    selected: (selected ?? list.firstOrNull?.id) == s.id,
                    onSelected: (_) => ref.read(newConsentWizardProvider.notifier).setSpecialty(s.id),
                  ),
                ),
            ],
          ),
        ),
      ),
      AsyncValue(:final error?, isLoading: false) => Row(
        children: [
          Expanded(
            child: Text(consentErrorMessage(l10n, error), style: TextStyle(color: AppColors.red600)),
          ),
          TextButton(onPressed: () => ref.invalidate(specialtiesProvider), child: Text(l10n.retry)),
        ],
      ),
      _ => const LinearProgressIndicator(),
    };
  }
}

class _ProcedureOptions extends ConsumerWidget {
  const _ProcedureOptions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final specialties = ref.watch(specialtiesProvider).value;
    final state = ref.watch(newConsentWizardProvider);
    final specialtyId = state.specialtyId ?? specialties?.firstOrNull?.id;
    if (specialtyId == null) return const SizedBox.shrink();
    final value = ref.watch(specialtyProceduresProvider(specialtyId));
    return switch (value) {
      AsyncValue(value: final list?, isLoading: false) when list.isEmpty => Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          l10n.wizardProceduresEmpty,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted),
        ),
      ),
      AsyncValue(value: final list?, isLoading: false) => Column(
        key: const Key('wizard-procedure-options'),
        children: [
          for (final (p, template) in list)
            _ProcedureOption(procedure: p, template: template, chosen: state.isChosen(p.id), full: state.procedures.length >= WizardState.maxProcedures),
        ],
      ),
      AsyncValue(:final error?, isLoading: false) => Row(
        children: [
          Expanded(
            child: Text(consentErrorMessage(l10n, error), style: TextStyle(color: AppColors.red600)),
          ),
          TextButton(onPressed: () => ref.invalidate(specialtyProceduresProvider(specialtyId)), child: Text(l10n.retry)),
        ],
      ),
      _ => const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

class _ProcedureOption extends ConsumerWidget {
  const _ProcedureOption({required this.procedure, required this.template, required this.chosen, required this.full});

  final Procedure procedure;
  final TemplateSummary? template;
  final bool chosen;
  final bool full;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final hasTemplate = procedure.templateId != null;
    final enabled = hasTemplate && (chosen || !full);
    void toggle() {
      if (!ref.read(newConsentWizardProvider.notifier).toggleProcedure(procedure)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.wizardMaxReached)));
      }
    }

    return Opacity(
      opacity: hasTemplate ? 1 : 0.55,
      child: InkWell(
        key: Key('wizard-procedure-${procedure.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: hasTemplate ? (enabled ? toggle : () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.wizardMaxReached)))) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Row(
            children: [
              Checkbox(value: chosen, onChanged: enabled ? (_) => toggle() : null),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(procedure.name(lang), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                    Text(procedure.name(lang == 'ar' ? 'en' : 'ar'), style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        if (procedure.localAnaesthesiaDefault) ToneBadge(l10n.wizardLaDefault, tone: Tone.violet, icon: LucideIcons.syringe),
                        if (procedure.radiographyDefault) ToneBadge(l10n.wizardRadDefault, tone: Tone.teal, icon: LucideIcons.scan),
                        if (!hasTemplate)
                          ToneBadge(l10n.wizardNoTemplate, key: Key('wizard-no-template-${procedure.id}'), tone: Tone.gray, icon: LucideIcons.fileX)
                        else if (template?.isDraft ?? false)
                          ToneBadge(l10n.wizardTemplateDraft, tone: Tone.amber, icon: LucideIcons.flaskConical),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A chosen procedure: its place, drag handle and arrows, the tooth and area blanks, its template's form fields, and
/// remove.
class _ChosenProcedure extends ConsumerStatefulWidget {
  const _ChosenProcedure({super.key, required this.index, required this.count, required this.item, required this.unpublished, required this.showErrors});

  final int index;
  final int count;
  final WizardProcedure item;
  final bool unpublished;
  final bool showErrors;

  @override
  ConsumerState<_ChosenProcedure> createState() => _ChosenProcedureState();
}

class _ChosenProcedureState extends ConsumerState<_ChosenProcedure> {
  late final _tooth = TextEditingController(text: widget.item.tooth);
  late final _area = TextEditingController(text: widget.item.area);

  @override
  void dispose() {
    _tooth.dispose();
    _area.dispose();
    super.dispose();
  }

  /// The tooth chart, opened with the valid numbers already typed; «Done» replaces the field with the marked teeth.
  Future<void> _openChart(String id) async {
    final teeth = await showToothChartSheet(context, initial: ToothNumbers.parse(_tooth.text));
    if (teeth == null || !mounted) return;
    final value = ToothNumbers.format(teeth);
    _tooth.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    ref.read(newConsentWizardProvider.notifier).setTooth(id, value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final wizard = ref.read(newConsentWizardProvider.notifier);
    final p = widget.item;
    final id = p.procedure.id;
    final toothError = !p.toothValid && (widget.showErrors || p.tooth.trim().length >= 2) ? l10n.wizardToothInvalid : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        key: Key('wizard-chosen-$id'),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: widget.unpublished ? AppColors.red600 : AppColors.line, width: widget.unpublished ? 1.6 : 1),
        ),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ReorderableDragStartListener(
                  index: widget.index,
                  child: Tooltip(
                    message: l10n.wizardDragHandle,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(LucideIcons.gripVertical, color: AppColors.faint),
                    ),
                  ),
                ),
                CircleAvatar(
                  radius: 12,
                  backgroundColor: BrandColors.soft,
                  child: Text(
                    '${widget.index + 1}',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: BrandColors.primary),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(p.procedure.name(lang), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                ),
                IconButton(
                  key: Key('wizard-up-$id'),
                  tooltip: l10n.wizardMoveUp,
                  visualDensity: VisualDensity.compact,
                  onPressed: widget.index == 0 ? null : () => wizard.moveProcedure(widget.index, widget.index - 1),
                  icon: const Icon(LucideIcons.arrowUp, size: 18),
                ),
                IconButton(
                  key: Key('wizard-down-$id'),
                  tooltip: l10n.wizardMoveDown,
                  visualDensity: VisualDensity.compact,
                  onPressed: widget.index == widget.count - 1 ? null : () => wizard.moveProcedure(widget.index, widget.index + 1),
                  icon: const Icon(LucideIcons.arrowDown, size: 18),
                ),
                IconButton(
                  key: Key('wizard-remove-$id'),
                  tooltip: l10n.wizardRemove,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => wizard.removeProcedure(id),
                  icon: Icon(LucideIcons.x, size: 18, color: AppColors.red600),
                ),
              ],
            ),
            if (widget.unpublished)
              Padding(
                padding: const EdgeInsets.only(bottom: 6, top: 2),
                child: Text(
                  l10n.wizardUnpublishedMark,
                  key: Key('wizard-unpublished-$id'),
                  style: TextStyle(color: AppColors.red600, fontSize: 12.5),
                ),
              ),
            const SizedBox(height: 4),
            LayoutBuilder(
              builder: (context, c) {
                final tooth = TextField(
                  key: Key('wizard-tooth-$id'),
                  controller: _tooth,
                  onChanged: (v) => wizard.setTooth(id, v),
                  keyboardType: TextInputType.text,
                  textDirection: TextDirection.ltr,
                  minLines: 1,
                  maxLines: 3,
                  inputFormatters: [LengthLimitingTextInputFormatter(WizardState.maxToothLength)],
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: l10n.wizardToothLabel,
                    hintText: '36',
                    prefixIcon: const Icon(LucideIcons.hash, size: 16),
                    suffixIcon: IconButton(
                      key: Key('wizard-tooth-chart-$id'),
                      tooltip: l10n.wizardToothChartOpen,
                      onPressed: () => _openChart(id),
                      icon: Icon(LucideIcons.grid3x3, size: 18, color: BrandColors.primary),
                    ),
                    errorText: toothError,
                    errorMaxLines: 3,
                  ),
                );
                final area = TextField(
                  key: Key('wizard-area-$id'),
                  controller: _area,
                  onChanged: (v) => wizard.setArea(id, v),
                  inputFormatters: [LengthLimitingTextInputFormatter(WizardState.maxAreaLength)],
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: l10n.wizardAreaLabel,
                    hintText: l10n.wizardAreaHint,
                    prefixIcon: const Icon(LucideIcons.mapPin, size: 16),
                  ),
                );
                // Side by side when there's room; otherwise the tooth numbers get the full width.
                if (c.maxWidth >= 480) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: tooth),
                      const SizedBox(width: 8),
                      Expanded(flex: 2, child: area),
                    ],
                  );
                }
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [tooth, const SizedBox(height: 8), area]);
              },
            ),
            const SizedBox(height: 4),
            Text(l10n.wizardToothHint, style: TextStyle(fontSize: 11.5, color: AppColors.faint)),
            ProcedureFieldsEditor(item: p, showErrors: widget.showErrors),
          ],
        ),
      ),
    );
  }
}
