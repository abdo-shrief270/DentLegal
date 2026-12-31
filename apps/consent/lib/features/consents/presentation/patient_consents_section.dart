import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../l10n/app_localizations.dart';
import 'consent_errors.dart';
import 'consent_providers.dart';
import 'records_page.dart';

/// A patient's consents on the patient page (`GET /dc/patients/{patient}/consents`, §12.4), newest first.
class PatientConsentsSection extends ConsumerWidget {
  const PatientConsentsSection({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(patientConsentsProvider(patientId));
    return switch (value) {
      AsyncValue(value: final items?, isLoading: false) when items.isEmpty => AppCard(
        key: const Key('patient-consents'),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 26),
        child: Column(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: BrandColors.soft,
              child: Icon(LucideIcons.fileText, color: BrandColors.primary),
            ),
            const SizedBox(height: 12),
            Text(l10n.patientNoConsents, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              l10n.patientNoConsentsBody,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
          ],
        ),
      ),
      AsyncValue(value: final items?, isLoading: false) => Column(
        key: const Key('patient-consents-list'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final c in items) ...[ConsentRow(consent: c, showPatient: false), const SizedBox(height: 10)],
        ],
      ),
      AsyncValue(:final error?, isLoading: false) => AppCard(
        key: const Key('patient-consents-error'),
        child: Row(
          children: [
            Icon(LucideIcons.triangleAlert, color: AppColors.amber600),
            const SizedBox(width: 10),
            Expanded(child: Text(consentErrorMessage(l10n, error))),
            TextButton(onPressed: () => ref.invalidate(patientConsentsProvider(patientId)), child: Text(l10n.retry)),
          ],
        ),
      ),
      _ => const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      ),
    };
  }
}
