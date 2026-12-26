import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../consents/domain/consent_models.dart';
import '../../../library/domain/library_models.dart';
import '../../domain/wizard_state.dart';
import '../wizard_controller.dart';

/// The form fields of a chosen procedure's template (`@field`), as the paper form's boxes: checkboxes as filter chips,
/// a single choice as choice chips, «Other» with its own line of text, and text fields. Required fields left empty are
/// marked once the doctor has tried to go on ([showErrors]).
class ProcedureFieldsEditor extends StatelessWidget {
  const ProcedureFieldsEditor({super.key, required this.item, required this.showErrors});

  final WizardProcedure item;
  final bool showErrors;

  @override
  Widget build(BuildContext context) =>
      TemplateFieldsEditor(procedureId: item.procedure.id, fields: item.fields, answerOf: item.answerOf, showErrors: showErrors);
}

/// The chosen general template's own form fields, under it in the type step: the same editor as a procedure's.
class GeneralFieldsEditor extends ConsumerWidget {
  const GeneralFieldsEditor({super.key, required this.showErrors});

  final bool showErrors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(newConsentWizardProvider);
    return TemplateFieldsEditor(procedureId: null, fields: state.generalFields, answerOf: state.generalAnswerOf, showErrors: showErrors);
  }
}

/// A template's form fields, answered into the wizard: a procedure's ([procedureId]) or, with null, the general
/// consent's own. Keys use the procedure id, or `general`.
class TemplateFieldsEditor extends StatelessWidget {
  const TemplateFieldsEditor({super.key, required this.procedureId, required this.fields, required this.answerOf, required this.showErrors});

  final String? procedureId;
  final List<TemplateField> fields;
  final FieldAnswer Function(String key) answerOf;
  final bool showErrors;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (fields.isEmpty) return const SizedBox.shrink();
    final id = procedureId ?? 'general';
    return Container(
      key: Key('wizard-fields-$id'),
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: BrandColors.soft.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons.clipboardList, size: 16, color: BrandColors.primary),
              const SizedBox(width: 6),
              Text(
                l10n.procedureFieldsTitle,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: BrandColors.primary),
              ),
            ],
          ),
          for (final f in fields)
            _FieldEditor(
              key: Key('wizard-field-$id-${f.key}'),
              procedureId: procedureId,
              field: f,
              answer: answerOf(f.key),
              missing: showErrors && f.isRequired && !answerOf(f.key).isAnswered(f),
            ),
        ],
      ),
    );
  }
}

class _FieldEditor extends ConsumerWidget {
  const _FieldEditor({super.key, required this.procedureId, required this.field, required this.answer, required this.missing});

  final String? procedureId;
  final TemplateField field;
  final FieldAnswer answer;
  final bool missing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final wizard = ref.read(newConsentWizardProvider.notifier);
    final f = field;
    final base = 'wizard-field-${procedureId ?? 'general'}-${f.key}';
    final single = f.type == TemplateFieldType.choice;

    Widget chip(String key, String label, bool selected, ValueChanged<bool> onSelected) => single
        ? ChoiceChip(key: Key(key), label: Text(label), selected: selected, onSelected: onSelected, visualDensity: VisualDensity.compact)
        : FilterChip(key: Key(key), label: Text(label), selected: selected, onSelected: onSelected, visualDensity: VisualDensity.compact);

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(f.label(lang), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              ),
              if (f.isRequired) ...[const SizedBox(width: 6), ToneBadge(l10n.procedureFieldsRequired, tone: Tone.red)],
            ],
          ),
          const SizedBox(height: 6),
          if (f.type == TemplateFieldType.text)
            _FieldText(
              key: Key('$base-text'),
              initial: answer.text,
              maxLength: TemplateField.textMaxLength,
              hint: f.label(lang == 'ar' ? 'en' : 'ar'),
              onChanged: (v) => wizard.setFieldText(procedureId, f.key, v),
            )
          else ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final o in f.options)
                  chip(
                    '$base-${o.key}',
                    o.label(lang),
                    answer.options.contains(o.key) && !(single && answer.otherChosen),
                    (on) => single ? wizard.chooseFieldOption(procedureId, f.key, on ? o.key : null) : wizard.toggleFieldOption(procedureId, f.key, o.key),
                  ),
                if (f.allowsOther)
                  chip(
                    '$base-other',
                    l10n.procedureFieldsOther,
                    answer.otherChosen,
                    (on) => wizard.setFieldOtherChosen(procedureId, f.key, on, single: single),
                  ),
              ],
            ),
            if (f.allowsOther && answer.otherChosen)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _FieldText(
                  key: Key('$base-other-text'),
                  initial: answer.other,
                  maxLength: TemplateField.otherMaxLength,
                  hint: l10n.procedureFieldsOtherHint,
                  label: l10n.procedureFieldsOther,
                  onChanged: (v) => wizard.setFieldOther(procedureId, f.key, v),
                ),
              ),
          ],
          if (missing)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.procedureFieldsMissing,
                key: Key('$base-missing'),
                style: TextStyle(color: AppColors.red600, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

/// A line of text with its own controller, so typing never moves the cursor.
class _FieldText extends StatefulWidget {
  const _FieldText({super.key, required this.initial, required this.maxLength, required this.onChanged, this.hint, this.label});

  final String initial;
  final int maxLength;
  final ValueChanged<String> onChanged;
  final String? hint;
  final String? label;

  @override
  State<_FieldText> createState() => _FieldTextState();
}

class _FieldTextState extends State<_FieldText> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    onChanged: widget.onChanged,
    inputFormatters: [LengthLimitingTextInputFormatter(widget.maxLength)],
    decoration: InputDecoration(
      isDense: true,
      filled: true,
      fillColor: AppColors.surface,
      labelText: widget.label,
      hintText: widget.hint,
      prefixIcon: const Icon(LucideIcons.pencilLine, size: 16),
    ),
  );
}
