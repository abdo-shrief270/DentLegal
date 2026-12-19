import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/section_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../consents/domain/consent_models.dart';
import '../../consents/presentation/consent_providers.dart';
import '../../consents/presentation/consent_routes.dart';
import '../../consents/presentation/widgets/consent_ui.dart';
import '../domain/signing_models.dart';
import 'patient_mode_page.dart' show signatoryRoleLabel;
import 'signing_errors.dart';
import 'signing_providers.dart';

/// The doctor's review of a signed and confirmed consent (`awaiting_doctor_finalization`): the record, the signature
/// from `signing-evidence`, the times and the revision. «إرسال للتعديل» returns it to draft; the final approval is
/// phase 5. Screenshots are blocked.
class DoctorReviewPage extends ConsumerStatefulWidget {
  const DoctorReviewPage({super.key, required this.consentId});

  final String consentId;

  @override
  ConsumerState<DoctorReviewPage> createState() => _DoctorReviewPageState();
}

class _DoctorReviewPageState extends ConsumerState<DoctorReviewPage> {
  bool _sending = false;

  Future<void> _sendBack() async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('send-back-dialog'),
        title: Text(l10n.signSendBackTitle),
        content: Text(l10n.signSendBackBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.signCancel)),
          FilledButton(key: const Key('send-back-confirm'), onPressed: () => Navigator.of(context).pop(true), child: Text(l10n.signSendBack)),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _sending = true);
    try {
      await ref.read(signingRepositoryProvider).sendBack(widget.consentId);
      if (!mounted) return;
      ref
        ..invalidate(consentDetailProvider(widget.consentId))
        ..invalidate(consentListProvider);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.signSentBack)));
      context.go(ConsentRoutes.detail(widget.consentId));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(signingErrorMessage(l10n, e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final consent = ref.watch(consentDetailProvider(widget.consentId));
    final evidence = ref.watch(signingEvidenceProvider(widget.consentId));
    final isDoctor = !(ref.watch(authControllerProvider)?.isStaff ?? false);
    final ready = consent.value?.summary.status == ConsentStatus.awaitingDoctorFinalization;
    final error = consent.error ?? evidence.error;
    return ScreenGuard(
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.signReviewTitle)),
        body: SafeArea(
          child: switch ((consent, evidence)) {
            (AsyncValue(value: final c?, isLoading: false), AsyncValue(value: final e?, isLoading: false)) => _Body(consent: c, evidence: e),
            _ when error != null && !consent.isLoading && !evidence.isLoading => StateMessage(
              key: const Key('review-error'),
              icon: LucideIcons.triangleAlert,
              color: AppColors.amber600,
              title: signingErrorMessage(l10n, error),
              action: OutlinedButton(
                onPressed: () => ref
                  ..invalidate(consentDetailProvider(widget.consentId))
                  ..invalidate(signingEvidenceProvider(widget.consentId)),
                child: Text(l10n.retry),
              ),
            ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
        bottomNavigationBar: !ready
            ? null
            : Material(
                color: AppColors.surface,
                elevation: 6,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            if (isDoctor) ...[
                              Expanded(
                                child: OutlinedButton.icon(
                                  key: const Key('review-send-back'),
                                  onPressed: _sending ? null : _sendBack,
                                  icon: _sending
                                      ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                      : const Icon(LucideIcons.undo2, size: 18),
                                  label: Text(l10n.signSendBack, overflow: TextOverflow.ellipsis),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: FilledButton.icon(
                                key: const Key('review-finalise'),
                                onPressed: null,
                                icon: const Icon(LucideIcons.stamp, size: 18),
                                label: Text(l10n.signFinalise, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(LucideIcons.hourglass, size: 13, color: AppColors.muted),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  isDoctor ? l10n.signFinalisePhase5 : l10n.signReviewDoctorOnly,
                                  key: const Key('review-phase5'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.consent, required this.evidence});

  final Consent consent;
  final SigningEvidence evidence;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final s = consent.summary;
    final signatory = evidence.signatory;
    String time(DateTime? t) => t == null ? '—' : ltr(DateFormat('yyyy-MM-dd  HH:mm', 'en').format(t.toLocal()));
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          key: const Key('doctor-review'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(s.patientName, style: Theme.of(context).textTheme.titleLarge)),
                      ConsentStatusBadge(status: s.status),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(ltr(s.number), style: TextStyle(color: AppColors.muted)),
                  if (consent.procedures.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      [for (final p in consent.procedures) p.name(lang)].join('، '),
                      style: TextStyle(color: AppColors.ink2, fontWeight: FontWeight.w600),
                    ),
                  ],
                ],
              ),
            ),
            SectionTitle(l10n.signReviewSignature, icon: LucideIcons.signature),
            AppCard(
              key: const Key('review-signature'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.line),
                    ),
                    padding: const EdgeInsets.all(6),
                    child: AspectRatio(aspectRatio: 2.2, child: _SignatureImage(url: evidence.signatureUrl)),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(LucideIcons.user, size: 16, color: BrandColors.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          [
                            signatoryRoleLabel(l10n, signatory.role),
                            if (signatory.role == SignatoryRole.patient) s.patientName else ?signatory.fullName,
                            ?signatory.relation,
                            if (signatory.idLast4 != null) ltr('•••• ${signatory.idLast4}'),
                          ].join('  ·  '),
                          key: const Key('review-signatory'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SectionTitle(l10n.signReviewTimes, icon: LucideIcons.clock),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, (icon, label, value, key)) in [
                    (LucideIcons.bookOpenCheck, l10n.signReviewReadAt, time(evidence.reviewCompletedAt), 'review-read-at'),
                    (LucideIcons.signature, l10n.signReviewSignedAt, time(evidence.signatureCapturedAt), 'review-signed-at'),
                    (LucideIcons.badgeCheck, l10n.signReviewConfirmedAt, time(evidence.confirmedAt), 'review-confirmed-at'),
                    (LucideIcons.gitCommitVertical, l10n.consentFieldRevision, '${evidence.revisionNo}', 'review-revision'),
                    (LucideIcons.hash, l10n.signReviewHash, evidence.documentSha256 == null ? '—' : ltr(_short(evidence.documentSha256!)), 'review-hash'),
                  ].indexed) ...[
                    if (i > 0) Divider(height: 1, color: AppColors.line),
                    Padding(
                      key: Key(key),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      child: Row(
                        children: [
                          Icon(icon, size: 18, color: BrandColors.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(label, style: TextStyle(color: AppColors.muted, fontSize: 13.5)),
                          ),
                          Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(l10n.signReviewNote, style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
          ],
        ),
      ),
    );
  }

  static String _short(String hash) => hash.length <= 16 ? hash : '${hash.substring(0, 8)}…${hash.substring(hash.length - 8)}';
}

/// The signature from its 5-minute link (the fake serves a `data:` URI).
class _SignatureImage extends StatelessWidget {
  const _SignatureImage({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final u = url;
    final missing = Center(
      child: Text(AppLocalizations.of(context).signReviewNoSignature, style: TextStyle(color: AppColors.muted)),
    );
    if (u == null) return missing;
    if (u.startsWith('data:')) {
      final data = UriData.parse(u);
      return Image.memory(data.contentAsBytes(), key: const Key('review-signature-image'), fit: BoxFit.contain);
    }
    return Image.network(u, key: const Key('review-signature-image'), fit: BoxFit.contain, errorBuilder: (_, _, _) => missing);
  }
}
