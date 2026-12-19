import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../consents/domain/consent_models.dart';
import '../../../consents/presentation/widgets/consent_document_view.dart' show BlockBadges;
import '../../../library/domain/library_models.dart';
import '../../../library/presentation/template_page.dart' show sectionTypeLabel;
import '../../../library/presentation/widgets/template_body_view.dart';
import '../../domain/change_rules.dart';
import '../customize_errors.dart';
import '../customize_page.dart' show EditorEntry, EntryStatus;
import '../customize_providers.dart';

/// One block in the editor: its type, policy badges (locked, mandatory, editable, addition only, deletion
/// restricted, review), both texts, what its policy means, the refusals of the last save, and the actions the
/// current mode allows. An action the policy refuses stays visible and explains why when tapped.
class BlockEditorCard extends StatelessWidget {
  const BlockEditorCard({
    super.key,
    required this.entry,
    required this.mode,
    required this.onAppend,
    required this.onAddAfter,
    required this.onReplace,
    required this.onRemove,
    required this.onEditAdded,
    required this.onUndo,
  });

  final EditorEntry entry;
  final EditorMode mode;
  final VoidCallback onAppend;
  final VoidCallback onAddAfter;
  final VoidCallback onReplace;
  final VoidCallback onRemove;
  final VoidCallback onEditAdded;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final block = entry.block;
    final key = block.key;
    final removed = entry.status == EntryStatus.removed;
    final (Color border, Color background) = switch (entry.status) {
      EntryStatus.original => (AppColors.line, AppColors.surface),
      EntryStatus.modified => (AppColors.amberLine, AppColors.surface),
      EntryStatus.added => (AppColors.green600.withValues(alpha: 0.45), AppColors.green50),
      EntryStatus.removed => (AppColors.redLine, AppColors.red50),
    };
    final hasErrors = entry.errors.isNotEmpty;
    return Container(
      key: Key('custom-block-$key'),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: hasErrors ? AppColors.red600 : border, width: hasErrors || entry.status != EntryStatus.original ? 1.4 : 1),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                block.sectionType == ChangeRules.additionsType ? l10n.customSectionAdditions : sectionTypeLabel(l10n, block.sectionType),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              switch (entry.status) {
                EntryStatus.original => const SizedBox.shrink(),
                EntryStatus.modified => ToneBadge(
                  l10n.customStatusModified,
                  key: Key('custom-status-modified-$key'),
                  tone: Tone.amber,
                  icon: LucideIcons.pencil,
                ),
                EntryStatus.added => ToneBadge(l10n.customStatusAdded, key: Key('custom-status-added-$key'), tone: Tone.green, icon: LucideIcons.plus),
                EntryStatus.removed => ToneBadge(l10n.customStatusRemoved, key: Key('custom-status-removed-$key'), tone: Tone.red, icon: LucideIcons.trash2),
              },
              BlockBadges(block: block),
              if (block.reviewOnChange) ToneBadge(l10n.customBadgeReview, key: Key('custom-review-badge-$key'), tone: Tone.violet, icon: LucideIcons.eye),
            ],
          ),
          const SizedBox(height: 8),
          Opacity(
            opacity: removed ? 0.45 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TemplateBodyView(source: block.bodyAr, languageCode: 'ar'),
                Divider(height: 18, color: AppColors.line),
                TemplateBodyView(source: block.bodyEn, languageCode: 'en'),
              ],
            ),
          ),
          if (removed) ...[
            const SizedBox(height: 8),
            _Note(
              key: Key('custom-removed-note-$key'),
              icon: LucideIcons.trash2,
              color: AppColors.red600,
              text: entry.removeReason == null ? l10n.customRemovedNote : l10n.customRemovedNoteReason(entry.removeReason!),
            ),
          ] else if (_policyNote(l10n, block) case final note?) ...[
            const SizedBox(height: 8),
            _Note(
              key: Key(block.editPolicy == EditPolicy.locked ? 'custom-locked-$key' : 'custom-policy-note-$key'),
              icon: block.editPolicy == EditPolicy.locked ? LucideIcons.lock : LucideIcons.info,
              color: AppColors.muted,
              text: note,
            ),
          ],
          for (final (i, code) in entry.errors.indexed) ...[
            const SizedBox(height: 6),
            _Note(key: Key('custom-error-$key-$i'), icon: LucideIcons.circleAlert, color: AppColors.red600, text: changeErrorMessage(l10n, code), strong: true),
          ],
          const SizedBox(height: 6),
          Wrap(spacing: 4, runSpacing: 0, children: _actions(context, l10n)),
        ],
      ),
    );
  }

  /// What the block's policy means for the doctor; null for a plain editable block.
  static String? _policyNote(AppLocalizations l10n, ConsentBlock b) {
    if (b.sectionType == ChangeRules.additionsType) return null;
    return switch (b.editPolicy) {
      EditPolicy.locked => b.mandatory ? '${l10n.customWhyLocked} ${l10n.customWhyMandatory}' : l10n.customWhyLocked,
      EditPolicy.additionOnly => b.mandatory ? '${l10n.customNoteAdditionOnly} ${l10n.customWhyMandatory}' : l10n.customNoteAdditionOnly,
      EditPolicy.deletionRestricted => b.mandatory ? l10n.customNoteRestrictedMandatory : l10n.customNoteRestricted,
      EditPolicy.editable => b.mandatory ? l10n.customWhyMandatory : null,
      EditPolicy.other => l10n.customWhyLocked,
    };
  }

  /// Why an append is refused, or null when it is allowed.
  static String? whyNoAppend(AppLocalizations l10n, ConsentBlock b) => ChangeRules.canAppend(b) ? null : l10n.customWhyLocked;

  static String? whyNoReplace(AppLocalizations l10n, ConsentBlock b) => switch (b.editPolicy) {
    EditPolicy.editable || EditPolicy.deletionRestricted => null,
    EditPolicy.locked => l10n.customWhyLocked,
    EditPolicy.additionOnly => l10n.customWhyAdditionOnly,
    _ => l10n.customWhyLocked,
  };

  static String? whyNoRemove(AppLocalizations l10n, ConsentBlock b) {
    if (b.mandatory) return l10n.customWhyMandatory;
    return switch (b.editPolicy) {
      EditPolicy.editable || EditPolicy.deletionRestricted => null,
      EditPolicy.locked => l10n.customWhyLocked,
      EditPolicy.additionOnly => l10n.customWhyAdditionOnly,
      EditPolicy.other => l10n.customWhyLocked,
    };
  }

  List<Widget> _actions(BuildContext context, AppLocalizations l10n) {
    final block = entry.block;
    final key = block.key;
    switch (entry.status) {
      case EntryStatus.removed:
        return [_Action(key: Key('custom-undo-$key'), icon: LucideIcons.undo2, label: l10n.customRestore, onPressed: onUndo)];
      case EntryStatus.added:
        return [
          _Action(key: Key('custom-edit-new-$key'), icon: LucideIcons.pencil, label: l10n.customEdit, onPressed: onEditAdded),
          _Action(key: Key('custom-discard-$key'), icon: LucideIcons.x, label: l10n.customDiscardBlock, onPressed: onUndo, color: AppColors.red600),
        ];
      case EntryStatus.original || EntryStatus.modified:
        break;
    }
    void refuse(String why) => ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const Key('custom-refusal'),
          content: Row(
            children: [
              const Icon(LucideIcons.lock, size: 16, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(child: Text(why)),
            ],
          ),
        ),
      );
    Widget gated(String id, IconData icon, String label, String? why, VoidCallback action, {Color? color}) => _Action(
      key: Key('custom-$id-$key'),
      icon: why == null ? icon : LucideIcons.lock,
      label: label,
      muted: why != null,
      color: color,
      onPressed: why == null ? action : () => refuse(why),
    );
    return [
      if (mode == EditorMode.additions) ...[
        gated('append', LucideIcons.textCursorInput, l10n.customAppend, whyNoAppend(l10n, block), onAppend),
        _Action(key: Key('custom-add-after-$key'), icon: LucideIcons.listPlus, label: l10n.customAddAfter, onPressed: onAddAfter),
        // The doctor's own blocks stay fully editable in every mode.
        if (ChangeRules.isAddition(key)) ...[
          gated('replace', LucideIcons.pencilLine, l10n.customReplace, null, onReplace),
          gated('remove', LucideIcons.trash2, l10n.customRemove, null, onRemove, color: AppColors.red600),
        ],
      ] else ...[
        gated('replace', LucideIcons.pencilLine, l10n.customReplace, whyNoReplace(l10n, block), onReplace),
        gated('remove', LucideIcons.trash2, l10n.customRemove, whyNoRemove(l10n, block), onRemove, color: AppColors.red600),
      ],
      if (entry.status == EntryStatus.modified) _Action(key: Key('custom-undo-$key'), icon: LucideIcons.undo2, label: l10n.customUndoEdits, onPressed: onUndo),
    ];
  }
}

class _Note extends StatelessWidget {
  const _Note({super.key, required this.icon, required this.color, required this.text, this.strong = false});

  final IconData icon;
  final Color color;
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Icon(icon, size: 14, color: color),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          text,
          style: TextStyle(fontSize: 12.5, color: color, height: 1.45, fontWeight: strong ? FontWeight.w700 : null),
        ),
      ),
    ],
  );
}

class _Action extends StatelessWidget {
  const _Action({super.key, required this.icon, required this.label, required this.onPressed, this.muted = false, this.color});

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool muted;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = muted ? AppColors.faint : color ?? BrandColors.primary;
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(foregroundColor: fg, visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 8)),
      icon: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
    );
  }
}
