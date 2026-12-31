import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/patient.dart';

/// A patient in a list: the name, the national ID as `•••• 1234`, the mobile as `05• ••• 4417`, the age when known,
/// the file number and the number of consents.
class PatientCard extends StatelessWidget {
  const PatientCard({super.key, required this.patient, this.onTap, this.trailing, this.selected = false});

  final Patient patient;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// Shown beside the results (two panes).
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: AppCard(
        key: Key('patient-card-${patient.id}'),
        color: selected ? BrandColors.soft : null,
        borderColor: selected ? BrandColors.primary : null,
        onTap: onTap,
        child: Row(
          children: [
            PatientAvatar(name: patient.fullName),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(patient.fullName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      if (patient.maskedNationalId != null) IdentifierChip(icon: LucideIcons.idCard, value: patient.maskedNationalId!),
                      if (patient.maskedMobile != null)
                        IdentifierChip(
                          icon: patient.mobileOwner == MobileOwner.guardian ? LucideIcons.shieldUser : LucideIcons.smartphone,
                          value: patient.maskedMobile!,
                        ),
                      if (patient.age != null) AgeChip(age: patient.age!),
                      if (patient.sex != null) SexChip(sex: patient.sex!),
                      if (patient.fileNo != null) IdentifierChip(icon: LucideIcons.folderOpen, value: patient.fileNo!),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ToneBadge(
                    l10n.patientConsentsCount(patient.consentsCount),
                    tone: patient.consentsCount > 0 ? Tone.blue : Tone.gray,
                    icon: LucideIcons.fileCheck,
                  ),
                ],
              ),
            ),
            trailing ?? (onTap == null ? const SizedBox.shrink() : Icon(rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight, color: AppColors.faint)),
          ],
        ),
      ),
    );
  }
}

/// An identifier with its icon, kept left to right inside Arabic text.
class IdentifierChip extends StatelessWidget {
  const IdentifierChip({super.key, required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: AppColors.muted),
      const SizedBox(width: 4),
      Text(
        ltr(value),
        style: TextStyle(color: AppColors.ink2, fontSize: 13, fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    ],
  );
}

/// The age in years, as recorded (never calculated).
class AgeChip extends StatelessWidget {
  const AgeChip({super.key, required this.age});

  final int age;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(LucideIcons.cake, size: 14, color: AppColors.muted),
      const SizedBox(width: 4),
      Text(AppLocalizations.of(context).cr1AgeYears(age), style: TextStyle(color: AppColors.ink2, fontSize: 13)),
    ],
  );
}

/// «ذكر» / «أنثى» in the app's language.
String patientSexLabel(AppLocalizations l10n, PatientSex sex) => switch (sex) {
  PatientSex.male => l10n.patientSexMale,
  PatientSex.female => l10n.patientSexFemale,
};

/// The symbol drawn next to the patient's sex.
IconData patientSexIcon(PatientSex sex) => sex == PatientSex.male ? LucideIcons.mars : LucideIcons.venus;

/// The patient's sex, when recorded.
class SexChip extends StatelessWidget {
  const SexChip({super.key, required this.sex});

  final PatientSex sex;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(patientSexIcon(sex), size: 14, color: AppColors.muted),
      const SizedBox(width: 4),
      Text(patientSexLabel(AppLocalizations.of(context), sex), style: TextStyle(color: AppColors.ink2, fontSize: 13)),
    ],
  );
}

/// The first letter of the name in a soft circle.
class PatientAvatar extends StatelessWidget {
  const PatientAvatar({super.key, required this.name, this.radius = 22});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: radius,
    backgroundColor: BrandColors.soft,
    child: Text(
      name.trim().isEmpty ? '?' : name.trim().characters.first,
      style: TextStyle(color: BrandColors.primary, fontWeight: FontWeight.w800, fontSize: radius * 0.8),
    ),
  );
}
