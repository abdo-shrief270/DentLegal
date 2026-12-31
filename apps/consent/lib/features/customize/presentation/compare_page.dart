import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/state_message.dart';
import '../../../l10n/app_localizations.dart';
import '../../consents/domain/consent_models.dart';
import '../../consents/presentation/consent_providers.dart';
import '../../library/presentation/template_page.dart' show sectionTypeLabel;
import '../domain/change_rules.dart';
import '../domain/customization_models.dart';
import 'customize_errors.dart';
import 'customize_providers.dart';
import 'widgets/diff_text.dart';
import 'widgets/revisions_sheet.dart' show formatCustomTime;

/// «مقارنة مع الأصل»: the saved revision against the template text (revision 1), from the server's word diff, per
/// language (insertions green and underlined, deletions red and struck through), and the list of saved changes with
/// their reasons. Unsaved edits are not in it ([unsaved] says so).
class ComparePage extends ConsumerStatefulWidget {
  const ComparePage({super.key, required this.consentId, this.unsaved = false});

  final String consentId;
  final bool unsaved;

  @override
  ConsumerState<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends ConsumerState<ComparePage> {
  BlockLanguage _lang = BlockLanguage.ar;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final diff = ref.watch(customizationDiffProvider(widget.consentId));
    final document = ref.watch(consentPreviewProvider(widget.consentId)).value;
    return ScreenGuard(
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text(l10n.customCompareTitle),
            bottom: TabBar(
              tabs: [
                Tab(key: const Key('custom-tab-diff'), text: l10n.customTabDiff),
                Tab(key: const Key('custom-tab-changes'), text: l10n.customTabChanges),
              ],
            ),
          ),
          body: SafeArea(
            child: switch (diff) {
              AsyncValue(value: final d?) => TabBarView(
                children: [
                  _DiffTab(diff: d, lang: _lang, document: document, unsaved: widget.unsaved, onLang: (l) => setState(() => _lang = l)),
                  _ChangesTab(changes: d.changes, document: document),
                ],
              ),
              AsyncValue(:final error?) => StateMessage(
                key: const Key('custom-diff-error'),
                icon: LucideIcons.triangleAlert,
                color: AppColors.amber600,
                title: customErrorMessage(l10n, error),
                action: OutlinedButton(onPressed: () => ref.invalidate(customizationDiffProvider(widget.consentId)), child: Text(l10n.retry)),
              ),
              _ => const Center(child: CircularProgressIndicator()),
            },
          ),
        ),
      ),
    );
  }
}

/// The label of a block by its key: its section type in [document], an additions block, or the key itself (a block
/// no longer in the document).
String blockLabel(AppLocalizations l10n, ConsentDocument? document, String? key) {
  if (key == null) return '';
  final block = document?.blocks.where((b) => b.key == key).firstOrNull;
  if (block != null) return block.sectionType == ChangeRules.additionsType ? l10n.customSectionAdditions : sectionTypeLabel(l10n, block.sectionType);
  if (ChangeRules.additionNo(key) != null) return l10n.customSectionAdditions;
  return l10n.customRemovedBlock;
}

class _DiffTab extends StatelessWidget {
  const _DiffTab({required this.diff, required this.lang, required this.document, required this.unsaved, required this.onLang});

  final CustomizationDiff diff;
  final BlockLanguage lang;
  final ConsentDocument? document;
  final bool unsaved;
  final ValueChanged<BlockLanguage> onLang;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final blocks = diff.blocks.where((b) => b.lang == lang).toList();
    return ListView(
      key: const Key('custom-diff'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        SegmentedButton<BlockLanguage>(
          key: const Key('custom-diff-lang'),
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: BlockLanguage.ar,
              label: Text(l10n.libraryArabic, key: const Key('custom-diff-ar')),
            ),
            ButtonSegment(
              value: BlockLanguage.en,
              label: Text(l10n.libraryEnglish, key: const Key('custom-diff-en')),
            ),
          ],
          selected: {lang},
          onSelectionChanged: (s) => onLang(s.single),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            Text.rich(TextSpan(text: l10n.customLegendInserted, style: DiffText.insertStyle())),
            Text.rich(TextSpan(text: l10n.customLegendDeleted, style: DiffText.deleteStyle())),
          ],
        ),
        if (unsaved) ...[
          const SizedBox(height: 10),
          Container(
            key: const Key('custom-diff-unsaved'),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.amber50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.amberLine),
            ),
            child: Text(l10n.customDiffUnsaved, style: TextStyle(color: AppColors.amberInk, fontSize: 12.5)),
          ),
        ],
        const SizedBox(height: 12),
        if (blocks.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: StateMessage(key: const Key('custom-diff-empty'), icon: LucideIcons.fileCheck, title: l10n.customDiffEmpty),
          ),
        for (final b in blocks) ...[
          Container(
            key: Key('custom-diff-${b.key}-${b.lang.name}'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(blockLabel(l10n, document, b.key), style: const TextStyle(fontWeight: FontWeight.w800)),
                    if (b.isAdded)
                      ToneBadge(l10n.customStatusAdded, tone: Tone.green, icon: LucideIcons.plus)
                    else if (b.isRemoved)
                      ToneBadge(l10n.customStatusRemoved, tone: Tone.red, icon: LucideIcons.trash2)
                    else
                      ToneBadge(l10n.customStatusModified, tone: Tone.amber, icon: LucideIcons.pencil),
                  ],
                ),
                const SizedBox(height: 8),
                DiffText(ops: b.ops, lang: b.lang),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _ChangesTab extends StatelessWidget {
  const _ChangesTab({required this.changes, required this.document});

  final List<ChangeRow> changes;
  final ConsentDocument? document;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (changes.isEmpty) return StateMessage(key: const Key('custom-changes-empty'), icon: LucideIcons.listChecks, title: l10n.customChangesEmpty);
    final rows = changes.reversed.toList();
    return ListView.separated(
      key: const Key('custom-changes'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) => _ChangeTile(row: rows[i], document: document, index: rows.length - 1 - i),
    );
  }
}

class _ChangeTile extends StatelessWidget {
  const _ChangeTile({required this.row, required this.document, required this.index});

  final ChangeRow row;
  final ConsentDocument? document;
  final int index;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Rows are per language: `added` (a new block when there was no text before, else appended text), `modified`
    // or `removed`.
    final (IconData icon, String label, Tone tone) = switch (row.op) {
      'added' when row.before == null => (LucideIcons.listPlus, l10n.customOpAddBlock, Tone.green),
      'added' => (LucideIcons.textCursorInput, l10n.customOpAppend, Tone.blue),
      'modified' => (LucideIcons.pencilLine, l10n.customOpReplace, Tone.amber),
      'removed' => (LucideIcons.trash2, l10n.customOpRemove, Tone.red),
      _ => (LucideIcons.dot, row.op, Tone.gray),
    };
    final (_, fg) = tone.colors;
    final text = row.op == 'removed' ? row.before : row.after;
    return Container(
      key: Key('custom-change-$index'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: fg),
              const SizedBox(width: 6),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      label,
                      style: TextStyle(fontWeight: FontWeight.w800, color: fg),
                    ),
                    if (row.key != null) Text('· ${blockLabel(l10n, document, row.key)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (row.lang != null) ToneBadge(row.lang == BlockLanguage.ar ? l10n.libraryArabic : l10n.libraryEnglish, tone: Tone.gray),
                    if (row.reviewFlag) ToneBadge(l10n.customBadgeReview, tone: Tone.violet, icon: LucideIcons.eye),
                  ],
                ),
              ),
              if (row.revisionNo != null) Text(l10n.customRevisionNo(row.revisionNo!), style: TextStyle(fontSize: 11.5, color: AppColors.faint)),
            ],
          ),
          if (row.reason != null && row.reason!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              key: Key('custom-change-reason-$index'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(color: AppColors.highlight, borderRadius: BorderRadius.circular(8)),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${l10n.customReasonLabel}: ',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    TextSpan(text: row.reason),
                  ],
                ),
                style: TextStyle(fontSize: 13, color: AppColors.ink),
              ),
            ),
          ],
          if (text != null && text.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(children: markupSpans(text.trim())),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textDirection: row.lang == BlockLanguage.en ? TextDirection.ltr : null,
              style: TextStyle(fontSize: 13, color: AppColors.ink2, height: 1.5, decoration: row.op == 'removed' ? TextDecoration.lineThrough : null),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            [if (row.authorName.isNotEmpty) row.authorName, formatCustomTime(context, row.createdAt)].where((s) => s.isNotEmpty).join('  ·  '),
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
