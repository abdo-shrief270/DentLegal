import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../consents/presentation/widgets/consent_ui.dart' show formatConsentDate;
import '../../domain/customization_models.dart';
import '../customize_errors.dart';
import '../customize_providers.dart';

/// The revisions of a record: number, mode, author, time, number of changes, and which is current.
Future<void> showRevisionsSheet(BuildContext context, String consentId) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  constraints: const BoxConstraints(maxWidth: 640),
  builder: (_) => RevisionsSheet(consentId: consentId),
);

/// A date and a 24-hour time, «19 ديسمبر 2026 · 10:05».
String formatCustomTime(BuildContext context, DateTime? at) {
  if (at == null) return '';
  final local = at.toLocal();
  return '${formatConsentDate(context, at)} · ${ltr('${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}')}';
}

String revisionModeLabel(AppLocalizations l10n, CustomizationMode mode) => switch (mode) {
  CustomizationMode.composed => l10n.customModeComposed,
  CustomizationMode.additionalText => l10n.customModeAdditional,
  CustomizationMode.advanced => l10n.customModeAdvanced,
  CustomizationMode.savedVersion => l10n.customModeSaved,
  CustomizationMode.other => l10n.customModeOther,
};

class RevisionsSheet extends ConsumerWidget {
  const RevisionsSheet({super.key, required this.consentId});

  final String consentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final revisions = ref.watch(customizationRevisionsProvider(consentId));
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      minChildSize: 0.35,
      maxChildSize: 0.92,
      builder: (context, scroll) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(l10n.customRevisions, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ),
          Expanded(
            child: switch (revisions) {
              AsyncValue(value: final list?) => ListView.separated(
                key: const Key('custom-revisions'),
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) => _RevisionTile(revision: list[i]),
              ),
              AsyncValue(:final error?) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(customErrorMessage(l10n, error), textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      OutlinedButton(onPressed: () => ref.invalidate(customizationRevisionsProvider(consentId)), child: Text(l10n.retry)),
                    ],
                  ),
                ),
              ),
              _ => const Center(child: CircularProgressIndicator()),
            },
          ),
        ],
      ),
    );
  }
}

class _RevisionTile extends StatelessWidget {
  const _RevisionTile({required this.revision});

  final CustomizationRevision revision;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final r = revision;
    return Container(
      key: Key('custom-revision-${r.revisionNo}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: r.isCurrent ? BrandColors.soft : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: r.isCurrent ? BrandColors.primary.withValues(alpha: 0.4) : AppColors.line),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: r.isCurrent ? BrandColors.primary : AppColors.bg2,
            child: Text(
              '${r.revisionNo}',
              style: TextStyle(fontWeight: FontWeight.w800, color: r.isCurrent ? Colors.white : AppColors.ink2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(l10n.customRevisionNo(r.revisionNo), style: const TextStyle(fontWeight: FontWeight.w800)),
                    if (r.isCurrent) ToneBadge(l10n.customCurrent, key: const Key('custom-revision-current'), tone: Tone.green, icon: LucideIcons.check),
                    ToneBadge(revisionModeLabel(l10n, r.mode), tone: Tone.gray),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  [if (r.authorName.isNotEmpty) r.authorName, formatCustomTime(context, r.createdAt)].where((s) => s.isNotEmpty).join('  ·  '),
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                ),
                if (r.revisionNo > 1) Text(l10n.customChangesCount(r.changesCount), style: TextStyle(fontSize: 12, color: AppColors.faint)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
