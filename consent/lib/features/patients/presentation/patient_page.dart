import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/section_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/access_errors.dart';
import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/app_localizations.dart';
import '../../consents/presentation/patient_consents_section.dart';
import '../../wizard/presentation/wizard_routes.dart';
import '../domain/patient.dart';
import 'patient_providers.dart';
import 'widgets/exam_sheets_section.dart';
import 'widgets/patient_card.dart';

/// A patient's identifiers, kept examination sheets (§9.4) and consents (§12.4), with «إقرار جديد لهذا المريض».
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
    // A readable column on a wide window; the page's own width when it sits in a pane.
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth <= 792 ? 16.0 : (constraints.maxWidth - 760) / 2;
        return ListView(
          padding: EdgeInsets.fromLTRB(side, 8, side, 24),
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
                  _IdentifierRow(
                    key: const Key('patient-mobile'),
                    icon: patient.mobileOwner == MobileOwner.guardian ? LucideIcons.shieldUser : LucideIcons.smartphone,
                    label: patient.mobileOwner == MobileOwner.guardian ? l10n.cr1PatientMobileGuardian : l10n.cr1PatientMobile,
                    value: patient.maskedMobile,
                  ),
                  Divider(height: 1, color: AppColors.line),
                  _IdentifierRow(
                    key: const Key('patient-age'),
                    icon: LucideIcons.cake,
                    label: l10n.cr1PatientAge,
                    value: patient.age == null ? null : l10n.cr1AgeYears(patient.age!),
                    latin: false,
                  ),
                  // «الجنس», only when recorded (optional, never read from the sheet).
                  if (patient.sex != null) ...[
                    Divider(height: 1, color: AppColors.line),
                    _IdentifierRow(
                      key: const Key('patient-sex'),
                      icon: patientSexIcon(patient.sex!),
                      label: l10n.patientSexLabel,
                      value: patientSexLabel(l10n, patient.sex!),
                      latin: false,
                    ),
                  ],
                  Divider(height: 1, color: AppColors.line),
                  _IdentifierRow(icon: LucideIcons.folderOpen, label: l10n.patientFileNoLabel, value: patient.fileNo),
                ],
              ),
            ),
            SectionTitle(l10n.searchExamSheets, icon: LucideIcons.fileImage),
            ExamSheetsSection(patientId: patient.id),
            SectionTitle(l10n.patientConsentsSection, icon: LucideIcons.fileCheck),
            FilledButton.icon(
              key: const Key('patient-new-consent'),
              onPressed: () => context.push(WizardRoutes.forPatient(patient.id)),
              icon: const Icon(LucideIcons.filePlus2, size: 18),
              label: Text(l10n.wizardNewForPatient),
            ),
            const SizedBox(height: 12),
            PatientConsentsSection(patientId: patient.id),
          ],
        );
      },
    );
  }
}

class _IdentifierRow extends StatelessWidget {
  const _IdentifierRow({super.key, required this.icon, required this.label, required this.value, this.latin = true});

  final IconData icon;
  final String label;
  final String? value;

  /// An identifier kept left to right inside Arabic text; false for words such as «٣٤ سنة».
  final bool latin;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      leading: Icon(icon, color: BrandColors.primary),
      title: Text(label, style: TextStyle(color: AppColors.muted, fontSize: 13)),
      subtitle: Text(
        value == null
            ? l10n.patientNotRecorded
            : latin
            ? ltr(value!)
            : value!,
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
