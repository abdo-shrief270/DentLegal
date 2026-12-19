import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/section_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/access_errors.dart';
import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/patient.dart';
import 'patient_providers.dart';
import 'widgets/patient_card.dart';

/// A patient's identifiers and consents. Consents are listed in a later step; for now the section is a placeholder.
class PatientPage extends ConsumerWidget {
  const PatientPage({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(patientProvider(patientId));
    return ScreenGuard(
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.patientPageTitle)),
        body: SafeArea(
          child: switch (value) {
            AsyncValue(value: final p?, isLoading: false) => _Body(patient: p),
            AsyncValue(:final error?, isLoading: false) => StateMessage(
              icon: LucideIcons.triangleAlert,
              color: AppColors.amber600,
              title: error is ApiError && error.status == 404 ? l10n.patientNotFound : accessErrorMessage(l10n, error) ?? l10n.patientLoadError,
              action: OutlinedButton(onPressed: () => ref.invalidate(patientProvider(patientId)), child: Text(l10n.retry)),
            ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.patient});

  final Patient patient;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              PatientAvatar(name: patient.fullName, radius: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(patient.fullName, key: const Key('patient-name'), style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(l10n.patientConsentsCount(patient.consentsCount), style: TextStyle(color: AppColors.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
        SectionTitle(l10n.patientIdentifiers, icon: LucideIcons.idCard),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _IdentifierRow(icon: LucideIcons.idCard, label: l10n.patientNationalIdLabel, value: patient.maskedNationalId),
              Divider(height: 1, color: AppColors.line),
              _IdentifierRow(icon: LucideIcons.folderOpen, label: l10n.patientFileNoLabel, value: patient.fileNo),
            ],
          ),
        ),
        SectionTitle(l10n.patientConsentsSection, icon: LucideIcons.fileCheck),
        AppCard(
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
              Text(
                patient.consentsCount == 0 ? l10n.patientNoConsents : l10n.patientConsentsCount(patient.consentsCount),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                patient.consentsCount == 0 ? l10n.patientNoConsentsBody : l10n.patientConsentsListSoon,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _IdentifierRow extends StatelessWidget {
  const _IdentifierRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      leading: Icon(icon, color: BrandColors.primary),
      title: Text(label, style: TextStyle(color: AppColors.muted, fontSize: 13)),
      subtitle: Text(
        value == null ? l10n.patientNotRecorded : ltr(value!),
        style: TextStyle(
          color: value == null ? AppColors.faint : AppColors.ink,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
