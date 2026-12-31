import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/app_localizations.dart';
import '../../consents/domain/consent_models.dart';
import '../../consents/presentation/consent_errors.dart';
import '../../consents/presentation/consent_providers.dart';
import '../../consents/presentation/widgets/consent_document_view.dart';
import '../domain/change_rules.dart';
import '../domain/customization_models.dart';
import 'customize_errors.dart';
import 'customize_providers.dart';
import 'customize_routes.dart';
import 'widgets/block_editor_card.dart';
import 'widgets/revisions_sheet.dart';
import 'widgets/save_mode.dart';
import 'widgets/text_edit_sheet.dart';

/// Width from which the editor and a live preview sit side by side.
const customizeWideBreakpoint = 900.0;

/// «تخصيص النص» of a draft (docs/dental-consent-api.md §10, plan §6.4). The document as blocks with their policy
/// badges; mode A adds text (an additions block after any block, or appended to `addition_only` and `editable`
/// blocks), mode B replaces the text of `editable` blocks and removes blocks that are not mandatory. Changes stay on
/// the device as §10 operations until «حفظ النسخة المخصصة لهذا المريض» saves them as a new revision, in the mode the
/// doctor chooses in the save bar (additional text, advanced, or the version for this patient, the default). On a
/// tablet the live result is shown beside the editor. Screenshots are blocked: it shows patient data.
class CustomizePage extends ConsumerWidget {
  const CustomizePage({super.key, required this.consentId});

  final String consentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final document = ref.watch(consentPreviewProvider(consentId));
    final hasChanges = ref.watch(customizeEditorProvider(consentId).select((s) => s.hasChanges));
    final doc = document.value;
    return PopScope(
      canPop: !hasChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard(context) && context.mounted) {
          ref.read(customizeEditorProvider(consentId).notifier).clear();
          context.pop();
        }
      },
      child: ScreenGuard(
        child: Scaffold(
          appBar: AppBar(
            title: Text(l10n.customTitle),
            actions: [
              IconButton(
                key: const Key('custom-open-compare'),
                tooltip: l10n.customCompare,
                onPressed: doc == null ? null : () => context.push(CustomizeRoutes.compare(consentId, unsaved: hasChanges)),
                icon: const Icon(LucideIcons.gitCompareArrows),
              ),
              IconButton(
                key: const Key('custom-open-revisions'),
                tooltip: l10n.customRevisions,
                onPressed: doc == null ? null : () => showRevisionsSheet(context, consentId),
                icon: const Icon(LucideIcons.history),
              ),
              PopupMenuButton<String>(
                key: const Key('custom-menu'),
                enabled: doc != null,
                onSelected: (v) => switch (v) {
                  'reset' => _reset(context, ref),
                  _ => context.push(CustomizeRoutes.review(consentId)),
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    key: const Key('custom-menu-reset'),
                    value: 'reset',
                    child: ListTile(leading: const Icon(LucideIcons.rotateCcw), title: Text(l10n.customReset), contentPadding: EdgeInsets.zero),
                  ),
                  PopupMenuItem(
                    key: const Key('custom-menu-review'),
                    value: 'review',
                    child: ListTile(leading: const Icon(LucideIcons.send), title: Text(l10n.customSubmitReview), contentPadding: EdgeInsets.zero),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: switch (document) {
              AsyncValue(value: final d?) => _Editor(consentId: consentId, document: d),
              AsyncValue(:final error?, isLoading: false) => StateMessage(
                key: const Key('custom-load-error'),
                icon: LucideIcons.triangleAlert,
                color: AppColors.amber600,
                title: consentErrorMessage(l10n, error),
                action: OutlinedButton(onPressed: () => ref.invalidate(consentPreviewProvider(consentId)), child: Text(l10n.retry)),
              ),
              _ => const Center(child: CircularProgressIndicator()),
            },
          ),
          bottomNavigationBar: doc == null ? null : _SaveBar(consentId: consentId, document: doc),
        ),
      ),
    );
  }

  Future<bool> _confirmDiscard(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('custom-discard-dialog'),
        title: Text(l10n.customDiscardTitle),
        content: Text(l10n.customDiscardBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.customKeepEditing)),
          FilledButton(
            key: const Key('custom-discard-confirm'),
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.red600),
            child: Text(l10n.customDiscard),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _reset(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final hasChanges = ref.read(customizeEditorProvider(consentId)).hasChanges;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('custom-reset-dialog'),
        icon: Icon(LucideIcons.rotateCcw, color: AppColors.amber600),
        title: Text(l10n.customResetTitle),
        content: Text(hasChanges ? '${l10n.customResetBody}\n\n${l10n.customResetDropsUnsaved}' : l10n.customResetBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.customCancel)),
          FilledButton(
            key: const Key('custom-reset-confirm'),
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.amber600),
            child: Text(l10n.customResetConfirm),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final base = ref.read(consentPreviewProvider(consentId)).value?.revisionNo;
      final result = await ref.read(customizationRepositoryProvider).reset(consentId, baseRevisionNo: base);
      ref.read(customizeEditorProvider(consentId).notifier).clear();
      invalidateCustomization(ref, consentId);
      messenger.showSnackBar(SnackBar(content: Text(l10n.customResetDone(result.revisionNo))));
    } on Object catch (e) {
      // A newer revision was saved meanwhile: read it, and let the doctor decide again.
      if (conflictRevision(e) != null) invalidateCustomization(ref, consentId);
      messenger.showSnackBar(SnackBar(content: Text(customErrorMessage(l10n, e))));
    }
  }
}

/// After a new revision: the preview (which records `preview_opened` for it when reloaded), the record, and the
/// revisions and diff are read again.
void invalidateCustomization(WidgetRef ref, String consentId) {
  ref.invalidate(consentPreviewProvider(consentId));
  ref.invalidate(consentDetailProvider(consentId));
  ref.invalidate(customizationRevisionsProvider(consentId));
  ref.invalidate(customizationDiffProvider(consentId));
}

/// The state of a block in the editor: as it was, changed, new (not saved yet), or to be removed.
enum EntryStatus { original, modified, added, removed }

/// One block of the editor, with the changes and refusals that concern it.
class EditorEntry {
  const EditorEntry({required this.block, required this.original, required this.status, this.addIndex, this.errors = const [], this.removeReason});

  /// The block as it will be saved (for a removed block, as it is now).
  final ConsentBlock block;

  /// The block in the revision being edited (null for a new block).
  final ConsentBlock? original;
  final EntryStatus status;

  /// The `add_block` change that makes a new block.
  final int? addIndex;
  final List<String> errors;
  final String? removeReason;
}

/// The editor's blocks: the current revision with the pending changes applied (leniently), and the blocks being
/// removed kept in place so they can be restored. Refusals ([errors], from the last save, and those the rules find
/// locally) go on the block they concern.
List<EditorEntry> editorEntries(List<ConsentBlock> base, List<ContentChange> changes, List<ChangeError> errors) {
  final applied = ChangeRules.apply(base, changes, strict: false);
  final byKey = {for (final b in base) b.key: b};
  final addIndexes = <String, int>{};
  final modified = <String>{};
  final removed = <String, RemoveBlockChange>{};
  for (final (i, c) in changes.indexed) {
    switch (c) {
      case AddBlockChange():
        if (applied.changeKeys[i] case final key?) addIndexes[key] = i;
      case AppendChange(:final key) || ReplaceChange(:final key):
        modified.add(key);
      case RemoveBlockChange(:final key):
        removed[key] = c;
    }
  }
  final present = {for (final b in applied.blocks) b.key};
  final problems = <String, List<String>>{};
  final seen = <int>{};
  for (final e in [...errors, ...applied.errors]) {
    if (!seen.add(e.index) || e.index >= changes.length) continue;
    final own = e.index < applied.changeKeys.length ? applied.changeKeys[e.index] : null;
    final key = own != null && (present.contains(own) || byKey.containsKey(own)) ? own : changes[e.index].targetKey;
    problems.putIfAbsent(key, () => []).add(e.code);
  }

  final entries = [
    for (final b in applied.blocks)
      EditorEntry(
        block: b,
        original: byKey[b.key],
        status: addIndexes.containsKey(b.key)
            ? EntryStatus.added
            : modified.contains(b.key)
            ? EntryStatus.modified
            : EntryStatus.original,
        addIndex: addIndexes[b.key],
        errors: problems[b.key] ?? const [],
      ),
  ];
  // Blocks being removed stay where they were, after the block they followed.
  for (final (i, b) in base.indexed) {
    if (present.contains(b.key)) continue;
    var at = 0;
    for (var p = i - 1; p >= 0; p--) {
      final found = entries.indexWhere((e) => e.block.key == base[p].key);
      if (found >= 0) {
        at = found + 1;
        break;
      }
    }
    entries.insert(
      at,
      EditorEntry(block: b, original: b, status: EntryStatus.removed, errors: problems[b.key] ?? const [], removeReason: removed[b.key]?.reason),
    );
  }
  return entries;
}

class _Editor extends ConsumerWidget {
  const _Editor({required this.consentId, required this.document});

  final String consentId;
  final ConsentDocument document;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(customizeEditorProvider(consentId));
    final entries = editorEntries(document.blocks, state.changes, state.errors);
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= customizeWideBreakpoint;
        final list = _EditorList(consentId: consentId, document: document, entries: entries, state: state);
        if (!wide) return list;
        final live = document.copyWith(
          blocks: [
            for (final e in entries)
              if (e.status != EntryStatus.removed) e.block,
          ],
        );
        return Row(
          key: const Key('custom-wide'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 11, child: list),
            VerticalDivider(width: 1, color: AppColors.line),
            Expanded(
              flex: 10,
              child: ColoredBox(
                color: AppColors.bg2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Row(
                        children: [
                          Icon(LucideIcons.eye, size: 17, color: BrandColors.primary),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              l10n.customLivePreview,
                              style: TextStyle(fontWeight: FontWeight.w800, color: BrandColors.primary),
                            ),
                          ),
                          if (state.hasChanges) Text(l10n.customUnsavedShort, style: TextStyle(fontSize: 12, color: AppColors.amberInk)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: KeyedSubtree(
                        key: const Key('custom-live-preview'),
                        child: ConsentDocumentView(document: live),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _EditorList extends ConsumerWidget {
  const _EditorList({required this.consentId, required this.document, required this.entries, required this.state});

  final String consentId;
  final ConsentDocument document;
  final List<EditorEntry> entries;
  final CustomizeState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editor = ref.read(customizeEditorProvider(consentId).notifier);
    final byKey = {for (final e in entries) e.block.key: e};
    final sections = groupBlocks([for (final e in entries) e.block]);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ModeBar(document: document, mode: state.mode, onMode: editor.setMode),
        Expanded(
          child: ListView(
            key: const Key('custom-editor-list'),
            padding: EdgeInsets.fromLTRB(14, 10, 14, 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              Text(
                state.mode == EditorMode.additions ? l10n.customModeAHelp : l10n.customModeBHelp,
                key: const Key('custom-mode-help'),
                style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.5),
              ),
              const SizedBox(height: 12),
              for (final section in sections) ...[
                _GroupHeading(section: section),
                for (final block in section.blocks) ...[
                  BlockEditorCard(
                    entry: byKey[block.key]!,
                    mode: state.mode,
                    onAppend: () => _append(context, ref, byKey[block.key]!),
                    onAddAfter: () => _addAfter(context, ref, block.key),
                    onReplace: () => _replace(context, ref, byKey[block.key]!),
                    onRemove: () => _remove(context, ref, byKey[block.key]!),
                    onEditAdded: () => _editAdded(context, ref, byKey[block.key]!),
                    onUndo: () {
                      final entry = byKey[block.key]!;
                      if (entry.addIndex != null) {
                        editor.undo(entry.addIndex!);
                      } else {
                        editor.undoBlock(block.key);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _addAfter(BuildContext context, WidgetRef ref, String afterKey) async {
    final l10n = AppLocalizations.of(context);
    final r = await showTextEditSheet(context, title: l10n.customAddBlockTitle, intro: l10n.customAddBlockIntro, requirement: TextRequirement.any);
    if (r == null) return;
    ref.read(customizeEditorProvider(consentId).notifier).addBlock(afterKey, bodyAr: r.ar, bodyEn: r.en);
  }

  Future<void> _editAdded(BuildContext context, WidgetRef ref, EditorEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final r = await showTextEditSheet(
      context,
      title: l10n.customAddBlockTitle,
      intro: l10n.customAddBlockIntro,
      initialAr: entry.block.bodyAr,
      initialEn: entry.block.bodyEn,
      requirement: TextRequirement.any,
    );
    if (r == null) return;
    ref.read(customizeEditorProvider(consentId).notifier).updateAdded(entry.addIndex!, bodyAr: r.ar, bodyEn: r.en);
  }

  Future<void> _append(BuildContext context, WidgetRef ref, EditorEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final original = entry.original ?? entry.block;
    // The pending appends are edited again; the text they go after is the block's text without them.
    final pending = ref.read(customizeEditorProvider(consentId)).changes.whereType<AppendChange>().where((c) => c.key == entry.block.key);
    String initial(BlockLanguage lang) => pending.where((c) => c.lang == lang).firstOrNull?.text ?? '';
    final r = await showTextEditSheet(
      context,
      title: l10n.customAppendTitle,
      intro: l10n.customAppendIntro,
      initialAr: initial(BlockLanguage.ar),
      initialEn: initial(BlockLanguage.en),
      usedAr: original.bodyAr.trimRight().length + 2,
      usedEn: original.bodyEn.trimRight().length + 2,
      requirement: TextRequirement.any,
    );
    if (r == null) return;
    ref.read(customizeEditorProvider(consentId).notifier).append(entry.block.key, texts: {BlockLanguage.ar: r.ar, BlockLanguage.en: r.en});
  }

  Future<void> _replace(BuildContext context, WidgetRef ref, EditorEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final r = await showTextEditSheet(
      context,
      title: l10n.customReplaceTitle,
      intro: entry.block.reviewOnChange ? '${l10n.customReplaceIntro}\n${l10n.customReviewFlagNote}' : l10n.customReplaceIntro,
      initialAr: entry.block.bodyAr,
      initialEn: entry.block.bodyEn,
      askReason: true,
      reasonRequired: ChangeRules.needsReason(entry.original ?? entry.block),
    );
    if (r == null) return;
    ref
        .read(customizeEditorProvider(consentId).notifier)
        .replace(entry.block.key, texts: {BlockLanguage.ar: r.ar, BlockLanguage.en: r.en}, original: entry.original ?? entry.block, reason: r.reason);
  }

  Future<void> _remove(BuildContext context, WidgetRef ref, EditorEntry entry) async {
    final reason = await showRemoveDialog(context, entry.block);
    if (reason == null) return;
    ref.read(customizeEditorProvider(consentId).notifier).remove(entry.block.key, reason: reason.isEmpty ? null : reason);
  }
}

/// Asks to confirm removing [block]; a `deletion_restricted` block needs a reason. Null when cancelled, else the
/// reason (possibly empty).
Future<String?> showRemoveDialog(BuildContext context, ConsentBlock block) => showDialog<String>(
  context: context,
  builder: (_) => _RemoveDialog(block: block),
);

class _RemoveDialog extends StatefulWidget {
  const _RemoveDialog({required this.block});

  final ConsentBlock block;

  @override
  State<_RemoveDialog> createState() => _RemoveDialogState();
}

class _RemoveDialogState extends State<_RemoveDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final required = ChangeRules.needsReason(widget.block);
    final ok = !required || _reason.text.trim().isNotEmpty;
    return AlertDialog(
      key: const Key('custom-remove-dialog'),
      icon: Icon(LucideIcons.trash2, color: AppColors.red600),
      title: Text(l10n.customRemoveTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(required ? l10n.customRemoveRestrictedBody : l10n.customRemoveBody),
            const SizedBox(height: 12),
            TextField(
              key: const Key('custom-remove-reason'),
              controller: _reason,
              autofocus: required,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: required ? l10n.customReasonRequired : l10n.customReasonOptional, counterText: ''),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.customCancel)),
        FilledButton(
          key: const Key('custom-remove-confirm'),
          onPressed: ok ? () => Navigator.pop(context, _reason.text.trim()) : null,
          style: FilledButton.styleFrom(backgroundColor: AppColors.red600),
          child: Text(l10n.customRemove),
        ),
      ],
    );
  }
}

/// The revision being edited and the mode switch, pinned above the blocks.
class _ModeBar extends StatelessWidget {
  const _ModeBar({required this.document, required this.mode, required this.onMode});

  final ConsentDocument document;
  final EditorMode mode;
  final ValueChanged<EditorMode> onMode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.customWorkingOn(document.revisionNo),
                  key: const Key('custom-base-revision'),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
              ),
              Text(ltr(document.number), style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ],
          ),
          const SizedBox(height: 8),
          SegmentedButton<EditorMode>(
            key: const Key('custom-mode'),
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: [
              ButtonSegment(
                value: EditorMode.additions,
                icon: const Icon(LucideIcons.listPlus, size: 16),
                label: Text(l10n.customModeA, key: const Key('custom-mode-a'), overflow: TextOverflow.ellipsis),
              ),
              ButtonSegment(
                value: EditorMode.advanced,
                icon: const Icon(LucideIcons.pencilLine, size: 16),
                label: Text(l10n.customModeB, key: const Key('custom-mode-b'), overflow: TextOverflow.ellipsis),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (sel) => onMode(sel.single),
          ),
        ],
      ),
    );
  }
}

class _GroupHeading extends StatelessWidget {
  const _GroupHeading({required this.section});

  final BlockSection section;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = switch (section.kind) {
      BlockSectionKind.procedure => l10n.consentGroupProcedure(section.procedureIndex ?? 0),
      BlockSectionKind.la => l10n.consentGroupLa,
      BlockSectionKind.radiography => l10n.consentGroupRad,
      BlockSectionKind.general => l10n.consentGroupGeneral,
      BlockSectionKind.closing => l10n.consentGroupClosing,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 2),
      child: Row(
        children: [
          Flexible(
            flex: 4,
            child: Text(
              title,
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: AppColors.ink2),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Divider(color: AppColors.line)),
        ],
      ),
    );
  }
}

/// The count of unsaved changes and «حفظ النسخة المخصصة لهذا المريض».
class _SaveBar extends ConsumerWidget {
  const _SaveBar({required this.consentId, required this.document});

  final String consentId;
  final ConsentDocument document;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(customizeEditorProvider(consentId));
    final count = state.changes.length;
    return Material(
      color: AppColors.surface,
      elevation: 6,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(count == 0 ? LucideIcons.circleCheck : LucideIcons.pencil, size: 15, color: count == 0 ? AppColors.faint : AppColors.amberInk),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      count == 0 ? l10n.customNoChanges : l10n.customPendingCount(count),
                      key: const Key('custom-pending-count'),
                      style: TextStyle(fontSize: 12.5, color: count == 0 ? AppColors.muted : AppColors.amberInk, fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (count > 0)
                    TextButton(
                      key: const Key('custom-clear'),
                      onPressed: state.saving ? null : () => ref.read(customizeEditorProvider(consentId).notifier).clear(),
                      child: Text(l10n.customClear),
                    ),
                ],
              ),
              if (count > 0) SaveModeField(consentId: consentId),
              const SizedBox(height: 4),
              FilledButton.icon(
                key: const Key('custom-save'),
                onPressed: count == 0 || state.saving
                    ? null
                    : count > ChangeRules.maxChanges
                    ? () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.customErrorTooManyChanges(ChangeRules.maxChanges))))
                    : () => _save(context, ref),
                style: FilledButton.styleFrom(backgroundColor: BrandColors.primary),
                icon: state.saving
                    ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(LucideIcons.save, size: 18),
                label: Text(l10n.customSave, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await ref.read(customizeEditorProvider(consentId).notifier).save(document.revisionNo);
      invalidateCustomization(ref, consentId);
      final flagged = result.warnings.isNotEmpty;
      messenger.showSnackBar(
        SnackBar(
          key: const Key('custom-saved'),
          duration: const Duration(seconds: 6),
          content: Text(flagged ? '${l10n.customSaved(result.revisionNo)} ${l10n.customSavedReview}' : l10n.customSaved(result.revisionNo)),
        ),
      );
      // After the frame that rebuilds the page with no pending changes, so the back guard lets it go.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.pop(true);
      });
    } on Object catch (e) {
      if (!context.mounted) return;
      final current = conflictRevision(e);
      if (current != null) {
        await _conflict(context, ref, current);
        return;
      }
      messenger.showSnackBar(SnackBar(key: const Key('custom-save-error'), content: Text(customErrorMessage(l10n, e))));
    }
  }

  /// 409 `revision_conflict`: someone saved a newer revision. Reloading reads it; the unsaved changes stay, to be
  /// checked against it on the next save.
  Future<void> _conflict(BuildContext context, WidgetRef ref, int current) async {
    final l10n = AppLocalizations.of(context);
    final reload = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('custom-conflict-dialog'),
        icon: Icon(LucideIcons.refreshCw, color: AppColors.amber600),
        title: Text(l10n.customConflictTitle),
        content: Text(current > 0 ? l10n.customConflictBody(current) : l10n.customErrorConflict),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.customCancel)),
          FilledButton(
            key: const Key('custom-conflict-reload'),
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: BrandColors.primary),
            child: Text(l10n.customReload),
          ),
        ],
      ),
    );
    if (reload != true || !context.mounted) return;
    invalidateCustomization(ref, consentId);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.customReloaded)));
  }
}
