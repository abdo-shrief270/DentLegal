import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../clinics/domain/clinic_models.dart';

/// Shares a text with the system share sheet. Overridden in tests.
final shareTextProvider = Provider<Future<void> Function(String text)>(
  (ref) =>
      (text) => SharePlus.instance.share(ShareParams(text: text)),
);

/// The employee's one-time access code, shown once: after an invitation or a re-issue. The code lives only in this
/// sheet; it can't be shown again, only replaced by a new one. The sheet closes only with «Done».
Future<void> showAccessCodeSheet(BuildContext context, {required String employeeName, required String clinicName, required AccessCode code}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => AccessCodeSheet(employeeName: employeeName, clinicName: clinicName, code: code),
    );

class AccessCodeSheet extends ConsumerWidget {
  const AccessCodeSheet({super.key, required this.employeeName, required this.clinicName, required this.code});

  final String employeeName;
  final String clinicName;
  final AccessCode code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final expires = code.expiresAt == null
        ? l10n.staffCodeValidFor
        : l10n.staffCodeValidUntil(DateFormat.yMMMd(locale).add_jm().format(code.expiresAt!.toLocal()));
    final shareText = l10n.staffCodeShareText(employeeName, clinicName, code.code);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 22, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          key: const Key('access-code-sheet'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: BrandColors.soft,
                  child: Icon(LucideIcons.keyRound, color: BrandColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(l10n.staffCodeTitle(employeeName), style: Theme.of(context).textTheme.titleLarge)),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
              decoration: BoxDecoration(color: BrandColors.soft, borderRadius: BorderRadius.circular(16)),
              child: SelectableText(
                code.code,
                key: const Key('access-code-value'),
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: 4, color: BrandColors.primary, fontFamily: 'monospace'),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              expires,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 14),
            Container(
              key: const Key('access-code-warning'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.amber50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.amber600.withValues(alpha: 0.35)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.eyeOff, size: 18, color: AppColors.amber600),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.staffCodeShownOnce,
                      style: TextStyle(color: AppColors.ink, fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(l10n.staffCodeInstructions, style: TextStyle(color: AppColors.muted, fontSize: 13)),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('access-code-copy'),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: code.code));
                      if (!context.mounted) return;
                      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(l10n.staffCodeCopied)));
                    },
                    icon: const Icon(LucideIcons.copy, size: 18),
                    label: Text(l10n.staffCodeCopy),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('access-code-share'),
                    onPressed: () => ref.read(shareTextProvider)(shareText),
                    icon: const Icon(LucideIcons.share2, size: 18),
                    label: Text(l10n.staffCodeShare),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton(key: const Key('access-code-done'), onPressed: () => Navigator.of(context).pop(), child: Text(l10n.staffCodeDone)),
          ],
        ),
      ),
    );
  }
}
