import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/language_button.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/auth_controller.dart';
import 'entitlement_providers.dart';

/// The doctor is signed in but may not use Dental Consent: no active DentLegal subscription, or the check failed.
/// Retry checks again; sign-out returns to the sign-in screen.
class EntitlementGatePage extends ConsumerWidget {
  const EntitlementGatePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final status = entitlementStatusOf(ref.watch(entitlementProvider));
    final failed = status == EntitlementStatus.failed;
    final checking = status == EntitlementStatus.checking;
    return Scaffold(
      appBar: AppBar(actions: const [LanguageButton(), SizedBox(width: 8)]),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: failed ? AppColors.amber50 : BrandColors.soft,
                    child: Icon(failed ? LucideIcons.cloudOff : LucideIcons.badgeAlert, size: 32, color: failed ? AppColors.amber600 : BrandColors.primary),
                  ),
                  const SizedBox(height: 18),
                  Text(failed ? l10n.gateCheckFailedTitle : l10n.gateTitle, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(
                    failed ? l10n.gateCheckFailedBody : l10n.gateBody,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 26),
                  FilledButton.icon(
                    key: const Key('gate-retry'),
                    onPressed: checking ? null : () => ref.invalidate(entitlementProvider),
                    icon: checking
                        ? SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Theme.of(context).colorScheme.onPrimary))
                        : const Icon(LucideIcons.refreshCw, size: 18),
                    label: Text(l10n.retry),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const Key('gate-sign-out'),
                    onPressed: () => ref.read(authControllerProvider.notifier).logout(),
                    icon: const Icon(LucideIcons.logOut, size: 18),
                    label: Text(l10n.signOut),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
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
