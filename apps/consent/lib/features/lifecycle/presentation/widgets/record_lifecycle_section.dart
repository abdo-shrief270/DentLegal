import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/section_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/time/clinic_time.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../consents/domain/consent_models.dart';
import '../../../consents/presentation/consent_preview_page.dart' show LinkedConsentCard;
import '../../../consents/presentation/consent_providers.dart';
import '../../../consents/presentation/consent_routes.dart';
import '../../../consents/presentation/widgets/consent_ui.dart';
import '../../../signing/presentation/signing_providers.dart';
import '../../../signing/presentation/widgets/witnesses_card.dart';
import '../../../wizard/presentation/wizard_routes.dart';
import '../lifecycle_errors.dart';
import '../lifecycle_routes.dart';
import 'signed_widgets.dart';

/// The record page's part about signing and after (§12): a withdrawn or superseded notice with the newer record, the
/// signed consent a withdrawal, addendum or corrected consent refers to, the signed file and its verification, the
/// records hanging off it, its witnesses, and the actions on a signed consent: «سحب الموافقة», «ملحق», «إقرار مُصحّح» (the doctor
/// only). A session left open on the device can be cancelled here.
class RecordLifecycleSection extends ConsumerWidget {
  const RecordLifecycleSection({super.key, required this.consent});

  final Consent consent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final s = consent.summary;
    final zone = consent.clinicTimezone;
    final isDoctor = !(ref.watch(authControllerProvider)?.isStaff ?? false);
    final withdrawal = consent.children.where((c) => c.kind == ConsentKind.withdrawal && c.status == ConsentStatus.signed).firstOrNull;
    final followUpParent = s.kind.isFollowUp ? s.parentId : null;
    final kindAllowsFollowUp = const {ConsentKind.treatment, ConsentKind.general, ConsentKind.ga}.contains(s.kind);
    final kindAllowsCorrection = const {ConsentKind.treatment, ConsentKind.general}.contains(s.kind);
    final children = [
      if (s.status == ConsentStatus.withdrawn) ...[
        const SizedBox(height: 12),
        LifecycleBanner(
          key: const Key('record-withdrawn'),
          icon: LucideIcons.ban,
          color: AppColors.red600,
          background: AppColors.red50,
          border: AppColors.redLine,
          title: l10n.finalWithdrawnBanner,
          body: consent.withdrawnAt == null ? null : l10n.finalWithdrawnOn(ltr(ClinicTime.format(consent.withdrawnAt, zone))),
          action: withdrawal == null
              ? null
              : TextButton.icon(
                  key: const Key('record-withdrawn-open'),
                  onPressed: () => context.push(ConsentRoutes.detail(withdrawal.id)),
                  icon: const Icon(LucideIcons.fileText, size: 16),
                  label: Text(l10n.finalOpenNumber(ltr(withdrawal.number))),
                ),
        ),
      ],
      if (s.status == ConsentStatus.superseded) ...[
        const SizedBox(height: 12),
        LifecycleBanner(
          key: const Key('record-superseded'),
          icon: LucideIcons.archive,
          color: AppColors.ink2,
          background: AppColors.bg2,
          border: AppColors.line2,
          title: l10n.finalSupersededBanner,
          body: consent.supersededAt == null ? null : l10n.finalSupersededOn(ltr(ClinicTime.format(consent.supersededAt, zone))),
          action: consent.supersededById == null
              ? null
              : TextButton.icon(
                  key: const Key('record-superseded-open'),
                  onPressed: () => context.push(ConsentRoutes.detail(consent.supersededById!)),
                  icon: const Icon(LucideIcons.fileCheck, size: 16),
                  label: Text(l10n.finalOpenCorrected),
                ),
        ),
      ],
      if (followUpParent != null) ...[
        const SizedBox(height: 12),
        LinkedConsentCard(
          key: const Key('record-follow-up-parent'),
          icon: LucideIcons.fileSignature,
          title: s.kind == ConsentKind.withdrawal ? l10n.finalWithdrawalOfTitle : l10n.finalAddendumOfTitle,
          body: l10n.finalParentCardBody,
          onTap: () => context.push(ConsentRoutes.detail(followUpParent)),
        ),
      ],
      if (consent.supersedesId != null) ...[
        const SizedBox(height: 12),
        LinkedConsentCard(
          key: const Key('record-supersedes'),
          icon: LucideIcons.fileDiff,
          title: l10n.finalCorrectsTitle,
          body: l10n.finalCorrectsBody,
          onTap: () => context.push(ConsentRoutes.detail(consent.supersedesId!)),
        ),
      ],
      if (s.status == ConsentStatus.awaitingPatientReview || s.status == ConsentStatus.awaitingSignature) ...[
        const SizedBox(height: 12),
        _CancelSession(consentId: consent.id),
      ],
      if (consent.signedAt != null) ...[SectionTitle(l10n.finalSignedSection, icon: LucideIcons.fileCheck2), SignedFilesCard(consent: consent)],
      // §11.1: the witnesses the final PDF lists, in the same order.
      if (consent.signedAt != null && consent.witnesses.isNotEmpty) ...[
        SectionTitle(l10n.witnessSignedSection, icon: LucideIcons.usersRound),
        WitnessesCard(
          key: const Key('record-witnesses'),
          entries: [for (final w in consent.witnesses) WitnessEntry(witness: w)],
          timezone: zone,
        ),
      ],
      if (s.status == ConsentStatus.signed && (kindAllowsFollowUp || (isDoctor && kindAllowsCorrection))) ...[
        SectionTitle(l10n.finalActionsSection, icon: LucideIcons.listPlus),
        AppCard(
          key: const Key('record-actions'),
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              if (kindAllowsFollowUp) ...[
                _ActionTile(
                  key: const Key('record-withdraw'),
                  icon: LucideIcons.fileX2,
                  color: AppColors.red600,
                  title: l10n.finalWithdrawAction,
                  subtitle: l10n.finalWithdrawActionHint,
                  onTap: () => context.push(LifecycleRoutes.withdraw(consent.id)),
                ),
                Divider(height: 1, color: AppColors.line),
                _ActionTile(
                  key: const Key('record-addendum'),
                  icon: LucideIcons.filePlus2,
                  color: AppColors.blue600,
                  title: l10n.finalAddendumAction,
                  subtitle: l10n.finalAddendumActionHint,
                  onTap: () => context.push(LifecycleRoutes.addendum(consent.id)),
                ),
              ],
              if (isDoctor && kindAllowsCorrection) ...[
                Divider(height: 1, color: AppColors.line),
                _ActionTile(
                  key: const Key('record-correction'),
                  icon: LucideIcons.fileDiff,
                  color: AppColors.violet600,
                  title: l10n.finalCorrectionAction,
                  subtitle: l10n.finalCorrectionActionHint,
                  onTap: () => context.push(WizardRoutes.correction(consent.id)),
                ),
              ],
            ],
          ),
        ),
      ],
      if (consent.children.isNotEmpty) ...[
        SectionTitle(l10n.finalChildrenSection, icon: LucideIcons.gitBranch),
        AppCard(
          key: const Key('record-children'),
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, c) in consent.children.indexed) ...[
                if (i > 0) Divider(height: 1, color: AppColors.line),
                ListTile(
                  key: Key('record-child-${c.id}'),
                  onTap: () => context.push(ConsentRoutes.detail(c.id)),
                  leading: Icon(_kindIcon(c.kind), color: AppColors.violet600),
                  title: Text(consentKindLabel(l10n, c.kind), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(ltr(c.number), style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
                  trailing: ConsentStatusBadge(status: c.status),
                ),
              ],
            ],
          ),
        ),
      ],
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  static IconData _kindIcon(ConsentKind kind) => switch (kind) {
    ConsentKind.ga => LucideIcons.bedDouble,
    ConsentKind.withdrawal => LucideIcons.fileX2,
    ConsentKind.addendum => LucideIcons.filePlus2,
    _ => LucideIcons.fileText,
  };
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({super.key, required this.icon, required this.color, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: color.withValues(alpha: 0.12),
        child: Icon(icon, color: color, size: 19),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(subtitle, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
      trailing: Icon(rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight, color: AppColors.faint),
    );
  }
}

/// The record was left in patient mode (or the cancellation on leaving failed): staff can end that session.
class _CancelSession extends ConsumerStatefulWidget {
  const _CancelSession({required this.consentId});

  final String consentId;

  @override
  ConsumerState<_CancelSession> createState() => _CancelSessionState();
}

class _CancelSessionState extends ConsumerState<_CancelSession> {
  bool _busy = false;

  Future<void> _cancel() async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('cancel-session-dialog'),
        title: Text(l10n.finalCancelSessionTitle),
        content: Text(l10n.finalCancelSessionBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.signCancel)),
          FilledButton(key: const Key('cancel-session-confirm'), onPressed: () => Navigator.of(context).pop(true), child: Text(l10n.finalCancelSession)),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(signingRepositoryProvider).cancelSession(widget.consentId);
      if (!mounted) return;
      ref
        ..invalidate(consentDetailProvider(widget.consentId))
        ..invalidate(consentListProvider);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(lifecycleErrorMessage(l10n, e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LifecycleBanner(
      key: const Key('record-session-open'),
      icon: LucideIcons.tablet,
      color: AppColors.blue600,
      background: AppColors.blue50,
      border: AppColors.blueLine,
      title: l10n.finalSessionOpenTitle,
      body: l10n.finalSessionOpenBody,
      action: OutlinedButton.icon(
        key: const Key('record-cancel-session'),
        onPressed: _busy ? null : _cancel,
        icon: _busy ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(LucideIcons.circleX, size: 18),
        label: Text(l10n.finalCancelSession),
      ),
    );
  }
}
