import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../core/time/clinic_time.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../consents/domain/consent_models.dart';
import '../../domain/lifecycle_models.dart';
import '../lifecycle_errors.dart';
import '../lifecycle_providers.dart';

/// A coloured notice with an icon, a title, a line of text and an optional action.
class LifecycleBanner extends StatelessWidget {
  const LifecycleBanner({
    super.key,
    required this.icon,
    required this.color,
    required this.background,
    required this.border,
    required this.title,
    this.body,
    this.action,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final Color border;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: border, width: 1.3),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 14.5),
                  ),
                  if (body != null) ...[const SizedBox(height: 3), Text(body!, style: TextStyle(color: AppColors.ink2, fontSize: 13, height: 1.45))],
                ],
              ),
            ),
          ],
        ),
        if (action != null) ...[const SizedBox(height: 10), Align(alignment: AlignmentDirectional.centerEnd, child: action)],
      ],
    ),
  );
}

/// Label–value rows in a card.
class InfoRows extends StatelessWidget {
  const InfoRows({super.key, required this.rows});

  /// (icon, label, value, key of the row, trailing widget).
  final List<(IconData, String, String, String?, Widget?)> rows;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, (icon, label, value, key, trailing)) in rows.indexed) ...[
          if (i > 0) Divider(height: 1, color: AppColors.line),
          Padding(
            key: key == null ? null : Key(key),
            padding: EdgeInsetsDirectional.fromSTEB(14, trailing == null ? 11 : 4, trailing == null ? 14 : 4, trailing == null ? 11 : 4),
            child: Row(
              children: [
                Icon(icon, size: 18, color: BrandColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(label, style: TextStyle(color: AppColors.muted, fontSize: 13.5)),
                ),
                Flexible(
                  flex: 2,
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

/// `9f2c4e1a…7b03d5e8`.
String shortHash(String? hash) => hash == null ? '—' : (hash.length <= 16 ? hash : '${hash.substring(0, 8)}…${hash.substring(hash.length - 8)}');

/// «19-12-2026 14:05 (+03:00)»: a time in the clinic's zone, saying which zone.
String clinicTimeLabel(DateTime? utc, String zone) => utc == null ? '—' : ltr('${ClinicTime.format(utc, zone)}  (${ClinicTime.offsetLabel(zone)})');

/// The signed record's details and files: when it was signed (clinic time), the verification code, who approved it,
/// and the PDF, the JSON export and the verification.
class SignedFilesCard extends StatelessWidget {
  const SignedFilesCard({super.key, required this.consent});

  final Consent consent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final code = consent.verificationCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoRows(
          key: const Key('signed-details'),
          rows: [
            (LucideIcons.calendarCheck, l10n.finalSignedAt, clinicTimeLabel(consent.signedAt, consent.clinicTimezone), 'signed-at', null),
            (
              LucideIcons.shieldCheck,
              l10n.finalVerificationCode,
              code == null ? '—' : ltr(code),
              'signed-code',
              code == null
                  ? null
                  : IconButton(
                      key: const Key('signed-code-copy'),
                      tooltip: l10n.finalCopyCode,
                      visualDensity: VisualDensity.compact,
                      icon: Icon(LucideIcons.copy, size: 17, color: AppColors.muted),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: code));
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.finalCodeCopied)));
                      },
                    ),
            ),
            if (consent.finalizedByName case final name? when name.isNotEmpty) (LucideIcons.stethoscope, l10n.finalApprovedBy, name, 'signed-by', null),
          ],
        ),
        const SizedBox(height: 10),
        RecordFileButtons(consent: consent),
      ],
    );
  }
}

/// «PDF», «JSON» and «التحقق من الملف». Each file is asked for afresh (its link lasts 5 minutes), then opened in a new
/// tab on the web or handed to the share sheet on a device.
class RecordFileButtons extends ConsumerStatefulWidget {
  const RecordFileButtons({super.key, required this.consent});

  final Consent consent;

  @override
  ConsumerState<RecordFileButtons> createState() => _RecordFileButtonsState();
}

class _RecordFileButtonsState extends ConsumerState<RecordFileButtons> {
  ConsentFileKind? _busy;

  Future<void> _open(ConsentFileKind kind) async {
    if (_busy != null) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = kind);
    try {
      final repo = ref.read(lifecycleRepositoryProvider);
      final files = await repo.files(widget.consent.id);
      final link = files.where((f) => f.kind == kind).firstOrNull ?? (throw const ApiError('file_link_failed', 'الملف غير متاح.', status: 404));
      final pdf = kind == ConsentFileKind.finalPdf;
      await ref
          .read(fileOpenerProvider)
          .open(
            url: link.url,
            bytes: () => repo.download(link),
            fileName: '${widget.consent.summary.number}.${pdf ? 'pdf' : 'json'}',
            mimeType: pdf ? 'application/pdf' : 'application/json',
          );
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(lifecycleErrorMessage(l10n, e))));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget icon(ConsentFileKind kind, IconData data) =>
        _busy == kind ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(data, size: 18);
    final compact = OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          key: const Key('final-open-pdf'),
          onPressed: _busy == null ? () => _open(ConsentFileKind.finalPdf) : null,
          icon: icon(ConsentFileKind.finalPdf, kIsWeb ? LucideIcons.externalLink : LucideIcons.share2),
          label: Text(kIsWeb ? l10n.finalOpenPdf : l10n.finalSharePdf),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('final-verify'),
                onPressed: () => showVerificationSheet(context, widget.consent),
                icon: const Icon(LucideIcons.shieldCheck, size: 18),
                style: compact,
                label: Text(l10n.finalVerify, maxLines: 2, textAlign: TextAlign.center),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('final-open-json'),
                onPressed: _busy == null ? () => _open(ConsentFileKind.jsonExport) : null,
                icon: icon(ConsentFileKind.jsonExport, LucideIcons.fileJson),
                style: compact,
                label: Text(l10n.finalJson, maxLines: 2, textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// «التحقق من الملف»: the server reads the stored PDF back, hashes it again and checks the record's history (§12.1).
Future<void> showVerificationSheet(BuildContext context, Consent consent) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _VerificationSheet(consent: consent),
  );
}

class _VerificationSheet extends ConsumerStatefulWidget {
  const _VerificationSheet({required this.consent});

  final Consent consent;

  @override
  ConsumerState<_VerificationSheet> createState() => _VerificationSheetState();
}

class _VerificationSheetState extends ConsumerState<_VerificationSheet> {
  @override
  void initState() {
    super.initState();
    // Checked again every time the sheet opens.
    ref.invalidate(consentVerificationProvider(widget.consent.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(consentVerificationProvider(widget.consent.id));
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85, maxWidth: 640),
        child: switch (value) {
          AsyncValue(value: final v?, isLoading: false) => _VerificationResult(verification: v, zone: widget.consent.clinicTimezone),
          AsyncValue(:final error?, isLoading: false) => Padding(
            key: const Key('verification-error'),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.triangleAlert, color: AppColors.amber600, size: 32),
                const SizedBox(height: 8),
                Text(lifecycleErrorMessage(l10n, error), textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: () => ref.invalidate(consentVerificationProvider(widget.consent.id)), child: Text(l10n.retry)),
              ],
            ),
          ),
          _ => Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [const CircularProgressIndicator(), const SizedBox(height: 12), Text(l10n.finalVerifying)]),
          ),
        },
      ),
    );
  }
}

class _VerificationResult extends StatelessWidget {
  const _VerificationResult({required this.verification, required this.zone});

  final ConsentVerification verification;
  final String zone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final v = verification;
    final ok = v.ok;
    final color = ok ? AppColors.green600 : AppColors.red600;
    String check(bool good) => good ? l10n.finalCheckPassed : l10n.finalCheckFailed;
    return ListView(
      key: const Key('verification-result'),
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      children: [
        Center(
          child: CircleAvatar(
            radius: 30,
            backgroundColor: ok ? AppColors.green50 : AppColors.red50,
            child: Icon(ok ? LucideIcons.shieldCheck : LucideIcons.shieldAlert, color: color, size: 30),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          ok ? l10n.finalVerifiedTitle : l10n.finalNotVerifiedTitle,
          key: Key(ok ? 'verification-ok' : 'verification-failed'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color),
        ),
        const SizedBox(height: 4),
        Text(
          ok ? l10n.finalVerifiedBody : l10n.finalNotVerifiedBody,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.ink2, fontSize: 13, height: 1.45),
        ),
        const SizedBox(height: 14),
        InfoRows(
          rows: [
            (LucideIcons.hash, l10n.consentHeaderNumber, ltr(v.number), null, null),
            (LucideIcons.calendarCheck, l10n.finalSignedAt, clinicTimeLabel(v.signedAt, zone), null, null),
            (LucideIcons.shieldCheck, l10n.finalVerificationCode, ltr(v.verificationCode ?? '—'), null, null),
            (LucideIcons.fileCheck, l10n.finalCheckFile, check(v.matches), 'verification-matches', null),
            (LucideIcons.link, l10n.finalCheckChain, check(v.chainOk), 'verification-chain', null),
            (LucideIcons.hash, l10n.finalStoredHash, ltr(shortHash(v.storedSha256)), null, null),
            (LucideIcons.hash, l10n.finalComputedHash, ltr(shortHash(v.computedSha256)), null, null),
          ],
        ),
      ],
    );
  }
}
