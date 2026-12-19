import 'package:dl_core/theme/app_colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/change_rules.dart';
import '../../domain/customization_models.dart';
import '../../domain/markup_edits.dart';
import '../customize_errors.dart';

/// What the doctor wrote: the Arabic and English texts and the reason, if asked for.
typedef TextEditResult = ({String ar, String en, String? reason});

/// How the texts must be filled: both (a new block, or replacing a text), or at least one (appending).
enum TextRequirement { both, any }

/// A sheet with the Arabic and English texts of a change, each with the bullet and bold toolbar and a character
/// counter against the 4,000-character limit of the resulting block text ([usedAr] / [usedEn] are taken by text that
/// stays, e.g. the block an append goes after).
Future<TextEditResult?> showTextEditSheet(
  BuildContext context, {
  required String title,
  String? intro,
  String initialAr = '',
  String initialEn = '',
  int usedAr = 0,
  int usedEn = 0,
  TextRequirement requirement = TextRequirement.both,
  bool askReason = false,
  bool reasonRequired = false,
}) => showModalBottomSheet<TextEditResult>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  constraints: const BoxConstraints(maxWidth: 760),
  builder: (_) => TextEditSheet(
    title: title,
    intro: intro,
    initialAr: initialAr,
    initialEn: initialEn,
    usedAr: usedAr,
    usedEn: usedEn,
    requirement: requirement,
    askReason: askReason || reasonRequired,
    reasonRequired: reasonRequired,
  ),
);

class TextEditSheet extends StatefulWidget {
  const TextEditSheet({
    super.key,
    required this.title,
    this.intro,
    this.initialAr = '',
    this.initialEn = '',
    this.usedAr = 0,
    this.usedEn = 0,
    this.requirement = TextRequirement.both,
    this.askReason = false,
    this.reasonRequired = false,
  });

  final String title;
  final String? intro;
  final String initialAr;
  final String initialEn;
  final int usedAr;
  final int usedEn;
  final TextRequirement requirement;
  final bool askReason;

  /// A `deletion_restricted` block: replacing its text needs a reason.
  final bool reasonRequired;

  @override
  State<TextEditSheet> createState() => _TextEditSheetState();
}

class _TextEditSheetState extends State<TextEditSheet> {
  late final _ar = TextEditingController(text: widget.initialAr);
  late final _en = TextEditingController(text: widget.initialEn);
  final _reason = TextEditingController();
  String? _arError;
  String? _enError;
  String? _formError;
  String? _reasonError;

  @override
  void dispose() {
    _ar.dispose();
    _en.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    String? check(String text, int used) {
      if (text.trim().isEmpty) return widget.requirement == TextRequirement.both ? l10n.customErrorTextMissing : null;
      if (text.length + used > ChangeRules.maxLength) return l10n.customErrorTooLong(ChangeRules.maxLength);
      final code = ChangeRules.checkText(text);
      return code == null ? null : changeErrorMessage(l10n, code);
    }

    setState(() {
      _arError = check(_ar.text, widget.usedAr);
      _enError = check(_en.text, widget.usedEn);
      _formError = widget.requirement == TextRequirement.any && _ar.text.trim().isEmpty && _en.text.trim().isEmpty ? l10n.customErrorTextMissing : null;
      _reasonError = widget.reasonRequired && _reason.text.trim().isEmpty ? l10n.customErrorReasonMissing : null;
    });
    if (_arError != null || _enError != null || _formError != null || _reasonError != null) return;
    Navigator.of(context).pop<TextEditResult>((ar: _ar.text.trim(), en: _en.text.trim(), reason: _reason.text.trim().isEmpty ? null : _reason.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        key: const Key('custom-sheet'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            if (widget.intro != null) ...[const SizedBox(height: 4), Text(widget.intro!, style: TextStyle(fontSize: 12.5, color: AppColors.muted))],
            const SizedBox(height: 12),
            MarkupField(controller: _ar, lang: BlockLanguage.ar, label: l10n.libraryArabic, used: widget.usedAr, errorText: _arError),
            const SizedBox(height: 12),
            MarkupField(controller: _en, lang: BlockLanguage.en, label: l10n.libraryEnglish, used: widget.usedEn, errorText: _enError),
            if (widget.askReason) ...[
              const SizedBox(height: 12),
              TextField(
                key: const Key('custom-reason'),
                controller: _reason,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: widget.reasonRequired ? l10n.customReasonRequired : l10n.customReasonOptional,
                  counterText: '',
                  errorText: _reasonError,
                ),
              ),
            ],
            if (_formError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _formError!,
                  key: const Key('custom-sheet-error'),
                  style: TextStyle(color: AppColors.red600),
                ),
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.customCancel)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    key: const Key('custom-sheet-save'),
                    onPressed: _submit,
                    style: FilledButton.styleFrom(backgroundColor: BrandColors.primary),
                    icon: const Icon(LucideIcons.check, size: 18),
                    label: Text(l10n.customApply),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A plain-text field in one language with a bullet and bold toolbar and a «n / max» counter.
class MarkupField extends StatefulWidget {
  const MarkupField({super.key, required this.controller, required this.lang, required this.label, this.used = 0, this.errorText});

  final TextEditingController controller;
  final BlockLanguage lang;
  final String label;

  /// Characters of the block taken by text that stays.
  final int used;
  final String? errorText;

  @override
  State<MarkupField> createState() => _MarkupFieldState();
}

class _MarkupFieldState extends State<MarkupField> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  void _apply(TextEdit Function(String text, int start, int end) edit) {
    final c = widget.controller;
    final r = edit(c.text, c.selection.start, c.selection.end);
    c.value = TextEditingValue(
      text: r.text,
      selection: TextSelection(baseOffset: r.start, extentOffset: r.end),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = widget.lang.name;
    final max = ChangeRules.maxLength - widget.used;
    final count = widget.controller.text.length;
    final over = count > max;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.label,
                style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink2),
              ),
            ),
            _ToolButton(key: Key('custom-bullet-$lang'), icon: LucideIcons.list, tooltip: l10n.customToolBullets, onPressed: () => _apply(toggleBullets)),
            _ToolButton(key: Key('custom-bold-$lang'), icon: LucideIcons.bold, tooltip: l10n.customToolBold, onPressed: () => _apply(toggleBold)),
          ],
        ),
        const SizedBox(height: 4),
        TextField(
          key: Key('custom-field-$lang'),
          controller: widget.controller,
          minLines: 3,
          maxLines: 10,
          keyboardType: TextInputType.multiline,
          textDirection: widget.lang == BlockLanguage.ar ? TextDirection.rtl : TextDirection.ltr,
          decoration: InputDecoration(
            hintText: widget.lang == BlockLanguage.ar ? l10n.customFieldHintAr : l10n.customFieldHintEn,
            hintTextDirection: widget.lang == BlockLanguage.ar ? TextDirection.rtl : TextDirection.ltr,
            errorText: widget.errorText,
            errorMaxLines: 3,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            l10n.customCounter(count, max < 0 ? 0 : max),
            key: Key('custom-counter-$lang'),
            textAlign: TextAlign.end,
            style: TextStyle(fontSize: 11.5, color: over ? AppColors.red600 : AppColors.faint, fontWeight: over ? FontWeight.w800 : null),
          ),
        ),
      ],
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({super.key, required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: tooltip,
    visualDensity: VisualDensity.compact,
    style: IconButton.styleFrom(backgroundColor: AppColors.bg2),
    icon: Icon(icon, size: 17, color: AppColors.ink2),
  );
}
