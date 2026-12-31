import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/state_message.dart';
import '../../../l10n/app_localizations.dart';
import '../../consents/domain/consent_models.dart';
import '../../consents/presentation/consent_errors.dart';
import '../../consents/presentation/consent_providers.dart';
import '../../consents/presentation/consent_routes.dart';
import 'widgets/signed_widgets.dart';

/// After «اعتماد نهائي» (§12.1): the record is signed. Its number, when it was signed (clinic time), the verification
/// code, the PDF to open or share, and the verification. A withdrawal or a corrected consent says what it did to the
/// earlier record. Screenshots are blocked: it shows patient data.
class FinalisedPage extends ConsumerWidget {
  const FinalisedPage({super.key, required this.consentId});

  final String consentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(consentDetailProvider(consentId));
    return ScreenGuard(
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.finalDoneAppBar),
          automaticallyImplyLeading: false,
          leading: IconButton(
            key: const Key('final-done-close'),
            tooltip: l10n.finalBackToRecord,
            icon: const Icon(LucideIcons.x),
            onPressed: () => context.go(ConsentRoutes.detail(consentId)),
          ),
        ),
        body: SafeArea(
          child: switch (value) {
            AsyncValue(value: final c?, isLoading: false) => _Body(consent: c),
            AsyncValue(:final error?, isLoading: false) => StateMessage(
              icon: LucideIcons.triangleAlert,
              color: AppColors.amber600,
              title: consentErrorMessage(l10n, error),
              action: OutlinedButton(onPressed: () => ref.invalidate(consentDetailProvider(consentId)), child: Text(l10n.retry)),
            ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.consent});

  final Consent consent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final s = consent.summary;
    final effect = switch (s.kind) {
      ConsentKind.withdrawal => l10n.finalDoneWithdrawalEffect,
      _ when consent.supersedesId != null => l10n.finalDoneCorrectionEffect,
      _ => null,
    };
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          key: const Key('final-done'),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            AppCard(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: AppColors.green50,
                    child: Icon(LucideIcons.badgeCheck, color: AppColors.green600, size: 34),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.finalDoneTitle,
                    key: const Key('final-done-title'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.finalDoneBody,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.ink2, fontSize: 13.5, height: 1.5),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    s.patientName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    ltr(s.number),
                    key: const Key('final-done-number'),
                    style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700, letterSpacing: 0.3),
                  ),
                ],
              ),
            ),
            if (effect != null) ...[
              const SizedBox(height: 12),
              LifecycleBanner(
                key: const Key('final-done-effect'),
                icon: LucideIcons.info,
                color: AppColors.violet600,
                background: AppColors.violet50,
                border: AppColors.violetLine,
                title: effect,
              ),
            ],
            const SizedBox(height: 12),
            SignedFilesCard(consent: consent),
            const SizedBox(height: 10),
            TextButton.icon(
              key: const Key('final-done-record'),
              onPressed: () => context.go(ConsentRoutes.detail(consent.id)),
              icon: const Icon(LucideIcons.fileText, size: 18),
              label: Text(l10n.finalBackToRecord),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.finalDoneNote,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
