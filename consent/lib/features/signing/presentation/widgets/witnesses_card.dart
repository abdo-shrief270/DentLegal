import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../core/time/clinic_time.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../consents/domain/consent_models.dart';

/// One row of [WitnessesCard]: the witness, and their drawing while the evidence still holds it.
class WitnessEntry {
  const WitnessEntry({required this.witness, this.signatureUrl});

  final ConsentWitness witness;
  final String? signatureUrl;
}

/// The optional witnesses (§11.1) as a numbered list, like the «الشهود / Witnesses» table of the clinic's forms: the
/// number, the name, when they signed (in the clinic's zone) and, while it exists, the drawing. [onRemove] adds a
/// delete button to each row; [footer] goes under the rows (the «إضافة شاهد» button on the doctor's review).
class WitnessesCard extends StatelessWidget {
  const WitnessesCard({super.key, required this.entries, required this.timezone, this.onRemove, this.removing, this.footer, this.emptyText});

  final List<WitnessEntry> entries;
  final String timezone;
  final ValueChanged<ConsentWitness>? onRemove;

  /// The witness being removed: its button shows progress and the others wait.
  final String? removing;
  final Widget? footer;
  final String? emptyText;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppCard(
      key: const Key('witnesses-card'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (entries.isEmpty && emptyText != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
              child: Row(
                children: [
                  Icon(LucideIcons.userRoundPlus, size: 18, color: AppColors.faint),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      emptyText!,
                      key: const Key('witnesses-empty'),
                      style: TextStyle(color: AppColors.muted, fontSize: 13.5),
                    ),
                  ),
                ],
              ),
            ),
          for (final (i, e) in entries.indexed) ...[
            if (i > 0) Divider(height: 1, color: AppColors.line),
            _WitnessRow(
              number: i + 1,
              entry: e,
              timezone: timezone,
              busy: removing == e.witness.id,
              onRemove: onRemove == null || (removing != null && removing != e.witness.id) ? null : () => onRemove!(e.witness),
              removeTooltip: l10n.witnessRemove,
            ),
          ],
          ?footer,
        ],
      ),
    );
  }
}

class _WitnessRow extends StatelessWidget {
  const _WitnessRow({
    required this.number,
    required this.entry,
    required this.timezone,
    required this.busy,
    required this.onRemove,
    required this.removeTooltip,
  });

  final int number;
  final WitnessEntry entry;
  final String timezone;
  final bool busy;
  final VoidCallback? onRemove;
  final String removeTooltip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final w = entry.witness;
    final url = entry.signatureUrl;
    return Padding(
      key: Key('witness-${w.id}'),
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: BrandColors.soft,
            child: Text(
              '$number',
              style: TextStyle(color: BrandColors.primary, fontWeight: FontWeight.w800, fontSize: 13.5),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  w.fullName,
                  key: Key('witness-name-${w.id}'),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                ),
                const SizedBox(height: 2),
                Text(
                  '${l10n.witnessNumber(number)}  ·  ${l10n.witnessSignedAt(ltr(ClinicTime.format(w.signedAt, timezone)))}',
                  style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                ),
              ],
            ),
          ),
          if (url != null) ...[
            const SizedBox(width: 8),
            Container(
              width: 96,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.line),
              ),
              padding: const EdgeInsets.all(3),
              child: SignatureUrlImage(url: url, key: Key('witness-signature-${w.id}')),
            ),
          ],
          if (onRemove != null || busy)
            IconButton(
              key: Key('witness-remove-${w.id}'),
              tooltip: removeTooltip,
              onPressed: busy ? null : onRemove,
              icon: busy
                  ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(LucideIcons.trash2, size: 19, color: AppColors.red600),
            )
          else
            const SizedBox(width: 8),
        ],
      ),
    );
  }
}

/// A drawing behind its 5-minute link, or a `data:` URI in fake mode; nothing when it can't be shown.
class SignatureUrlImage extends StatelessWidget {
  const SignatureUrlImage({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    if (url.startsWith('data:')) {
      return Image.memory(UriData.parse(url).contentAsBytes(), fit: BoxFit.contain);
    }
    return Image.network(url, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink());
  }
}
