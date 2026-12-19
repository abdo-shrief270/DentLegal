import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/consent_models.dart';
import 'consent_errors.dart';
import 'consent_providers.dart';
import '../../customize/presentation/customize_routes.dart';
import 'consent_routes.dart';
import 'widgets/consent_document_view.dart';

/// The generated document of a draft (`POST /dc/consents/{id}/preview`), in both languages, with the linked GA
/// consent when there is one. «تخصيص النص» opens the editor for a draft; after a customised revision is saved the
/// preview is loaded again, so the server records `preview_opened` for that revision before it can be presented.
/// The patient mode comes in the next phase. Screenshots are blocked: it shows patient data.
class ConsentPreviewPage extends ConsumerWidget {
  const ConsentPreviewPage({super.key, required this.consentId});

  final String consentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final document = ref.watch(consentPreviewProvider(consentId));
    // For the linked records (GA, or the treatment record of a GA consent); the document works without it.
    final consent = ref.watch(consentDetailProvider(consentId)).value;
    return ScreenGuard(
      child: Scaffold(
        appBar: AppBar(
          title: Text(consent?.summary.kind == ConsentKind.ga ? l10n.consentGaPreviewTitle : l10n.consentPreviewTitle),
          actions: [
            if (document.value != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: Center(
                  child: Text(ltr(document.value!.number), style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: switch (document) {
            AsyncValue(value: final d?, isLoading: false) => _Body(document: d, consent: consent),
            AsyncValue(:final error?, isLoading: false) => StateMessage(
              key: const Key('consent-preview-error'),
              icon: LucideIcons.triangleAlert,
              color: AppColors.amber600,
              title: consentErrorMessage(l10n, error),
              action: OutlinedButton(onPressed: () => ref.invalidate(consentPreviewProvider(consentId)), child: Text(l10n.retry)),
            ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
        bottomNavigationBar: document.value == null ? null : _Actions(consentId: consentId, canCustomize: consent?.isDraft ?? false),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.document, required this.consent});

  final ConsentDocument document;
  final Consent? consent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final gaId = consent?.summary.gaConsentId;
    final parentId = consent?.summary.kind == ConsentKind.ga ? consent?.summary.parentId : null;
    final view = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980),
        child: ConsentDocumentView(
          document: document,
          leading: [
            if (document.isDraft) const DraftBanner(),
            if (document.revisionNo > 1) CustomRevisionBanner(revisionNo: document.revisionNo),
            if (gaId != null) ...[
              LinkedConsentCard(
                key: const Key('consent-ga-card'),
                icon: LucideIcons.bedDouble,
                title: l10n.consentGaCardTitle,
                body: l10n.consentGaCardBody,
                onTap: () => context.push(ConsentRoutes.preview(gaId)),
              ),
              const SizedBox(height: 12),
            ],
            if (parentId != null) ...[
              LinkedConsentCard(
                key: const Key('consent-parent-card'),
                icon: LucideIcons.fileText,
                title: l10n.consentParentCardTitle,
                body: l10n.consentParentCardBody,
                onTap: () => context.push(ConsentRoutes.preview(parentId)),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
    if (!document.isDraft) return view;
    return Stack(
      children: [
        view,
        const Positioned.fill(child: DraftWatermark()),
      ],
    );
  }
}

/// A card that opens a linked record.
class LinkedConsentCard extends StatelessWidget {
  const LinkedConsentCard({super.key, required this.icon, required this.title, required this.body, required this.onTap});

  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      button: true,
      child: AppCard(
        color: AppColors.violet50,
        borderColor: AppColors.violetLine,
        onTap: onTap,
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.violet600.withValues(alpha: 0.12),
              child: Icon(icon, color: AppColors.violet600, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.violet600),
                  ),
                  const SizedBox(height: 2),
                  Text(body, style: TextStyle(fontSize: 12.5, color: AppColors.ink2)),
                ],
              ),
            ),
            Icon(rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight, color: AppColors.violet600),
          ],
        ),
      ),
    );
  }
}

/// The revision shown is a version customised for this patient (revision 2 or later).
class CustomRevisionBanner extends StatelessWidget {
  const CustomRevisionBanner({super.key, required this.revisionNo});

  final int revisionNo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      key: const Key('custom-preview-revision'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.blue50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.blueLine, width: 1.4),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.filePen, color: AppColors.blue600),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.customPreviewRevision(revisionNo),
                  style: TextStyle(color: AppColors.blue600, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(l10n.customPreviewRevisionBody, style: TextStyle(color: AppColors.ink2, fontSize: 12.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Customise opens the editor (drafts only); present comes in the next phase; save returns home (the draft is
/// already saved on the server).
class _Actions extends StatelessWidget {
  const _Actions({required this.consentId, required this.canCustomize});

  final String consentId;
  final bool canCustomize;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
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
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('consent-customize'),
                      onPressed: canCustomize ? () => context.push(CustomizeRoutes.editor(consentId)) : null,
                      icon: const Icon(LucideIcons.pencilLine, size: 18),
                      label: Text(l10n.consentCustomize, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('consent-present'),
                      onPressed: null,
                      icon: const Icon(LucideIcons.tablet, size: 18),
                      label: Text(l10n.consentPresent, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(LucideIcons.hourglass, size: 13, color: AppColors.muted),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        l10n.customPresentNextPhase,
                        key: const Key('consent-next-phase'),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                key: const Key('consent-save-draft'),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.consentDraftSaved)));
                  context.go('/home');
                },
                style: FilledButton.styleFrom(backgroundColor: BrandColors.primary),
                icon: const Icon(LucideIcons.save, size: 18),
                label: Text(l10n.consentSaveDraft),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
