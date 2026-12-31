import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/access_errors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/patient.dart';
import '../patient_providers.dart';
import 'patient_card.dart';
import 'patient_identity_form.dart';

/// The field messages of a 422 `validation_failed` from `POST /dc/patients` or `/match`, from its stable codes
/// (`details.codes`, docs/dental-consent-api.md §9.2), never from the message text. An unknown code is shown as that
/// field's generic «invalid» message. Empty for any other error.
Map<PatientField, String> patientFieldErrors(AppLocalizations l10n, Object error) {
  if (error is! ApiError || error.code != 'validation_failed') return const {};
  final codes = error.details['codes'];
  if (codes is! Map) return const {};
  final out = <PatientField, String>{};
  for (final field in PatientField.values) {
    final list = codes[field.key];
    if (list is! List || list.isEmpty) continue;
    final c = list.map((e) => '$e').toSet();
    out[field] = switch (field) {
      PatientField.fullName => c.contains('required') ? l10n.patientNameRequired : l10n.cr1ErrorNameInvalid,
      PatientField.nationalId => c.contains('required') ? l10n.cr1NationalIdRequired : l10n.patientNationalIdInvalid,
      PatientField.mobile => c.contains('required') ? l10n.cr1MobileRequired : l10n.cr1MobileInvalid,
      PatientField.age => l10n.cr1AgeInvalid,
      PatientField.fileNo => c.contains('invalid_format') ? l10n.patientFileNoInvalid : l10n.cr1ErrorFileNoInvalid,
    };
  }
  return out;
}

/// What the banner says: «check the marked fields» for a 422 with field codes, else the usual message.
String patientErrorMessage(AppLocalizations l10n, Object error) =>
    patientFieldErrors(l10n, error).isNotEmpty ? l10n.cr1ErrorValidation : errorMessage(l10n, error);

/// The last failure of the add-patient flow, above the form or the duplicate review.
class PatientErrorBanner extends StatelessWidget {
  const PatientErrorBanner({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      key: const Key('patient-add-error'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.red50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.redLine),
      ),
      child: Row(
        children: [
          Icon(isOfflineError(error) ? LucideIcons.wifiOff : LucideIcons.circleAlert, color: AppColors.red600, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(patientErrorMessage(l10n, error), style: TextStyle(color: AppColors.red600)),
          ),
        ],
      ),
    );
  }
}

/// One of the three outcomes of the duplicate check (plan §7). [onOpen] is called with the patient the user opens or
/// links to; the add-patient page opens it, the examination-sheet reading links it.
class DuplicateReview extends ConsumerWidget {
  const DuplicateReview({super.key, required this.review, required this.busy, required this.onOpen});

  final AddPatientReview review;
  final bool busy;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final flow = ref.read(addPatientFlowProvider.notifier);
    final open = onOpen;

    final edit = TextButton.icon(
      key: const Key('patient-edit-details'),
      onPressed: busy ? null : flow.backToForm,
      icon: const Icon(LucideIcons.pencil, size: 18),
      label: Text(l10n.patientEditDetails),
    );

    Widget existing(Patient? p, String? id) =>
        p != null ? PatientCard(patient: p) : Text(l10n.patientExistingUnavailable, style: TextStyle(color: AppColors.muted));

    final children = switch (review.outcome) {
      NationalIdDuplicate(:final patientId, :final patient) => [
        _Notice(key: const Key('patient-outcome-national-id'), tone: _NoticeTone.red, title: l10n.patientIdMatchTitle, body: l10n.patientIdMatchBody),
        const SizedBox(height: 14),
        existing(patient, patientId),
        const SizedBox(height: 18),
        if (patientId != null)
          FilledButton.icon(
            key: const Key('patient-open-existing'),
            onPressed: () => open(patientId),
            icon: const Icon(LucideIcons.folderOpen, size: 18),
            label: Text(l10n.patientOpenThis),
          ),
        const SizedBox(height: 6),
        edit,
      ],
      FileNoDuplicate(:final patientId, :final patient) => [
        _Notice(key: const Key('patient-outcome-file-no'), tone: _NoticeTone.amber, title: l10n.patientFileMatchTitle, body: l10n.patientFileMatchBody),
        const SizedBox(height: 14),
        existing(patient, patientId),
        const SizedBox(height: 18),
        if (patientId != null)
          OutlinedButton.icon(
            key: const Key('patient-open-existing'),
            onPressed: busy ? null : () => open(patientId),
            icon: const Icon(LucideIcons.folderOpen, size: 18),
            label: Text(l10n.patientOpenExisting),
          ),
        const SizedBox(height: 8),
        FilledButton(
          key: const Key('patient-continue-new'),
          onPressed: busy ? null : flow.createAnyway,
          child: busy ? const _Spinner() : Text(l10n.patientContinueAsNew),
        ),
        const SizedBox(height: 6),
        edit,
      ],
      PossibleMatches(:final patients, :final sameMobile) => [
        if (patients.isNotEmpty) ...[
          _Notice(key: const Key('patient-outcome-names'), tone: _NoticeTone.blue, title: l10n.patientPossibleTitle, body: l10n.patientPossibleBody),
          const SizedBox(height: 14),
          for (final p in patients) ...[PatientCard(patient: p, onTap: busy ? null : () => open(p.id)), const SizedBox(height: 10)],
        ],
        if (sameMobile.isNotEmpty) ...[
          if (patients.isNotEmpty) const SizedBox(height: 8),
          _Notice(key: const Key('patient-outcome-mobile'), tone: _NoticeTone.blue, title: l10n.cr1MobileMatchTitle, body: l10n.cr1MobileMatchBody),
          const SizedBox(height: 14),
          for (final p in sameMobile) ...[PatientCard(patient: p, onTap: busy ? null : () => open(p.id)), const SizedBox(height: 10)],
        ],
        const SizedBox(height: 8),
        FilledButton(
          key: const Key('patient-create-new'),
          onPressed: busy ? null : flow.createAnyway,
          child: busy ? const _Spinner() : Text(l10n.patientCreateNew),
        ),
        const SizedBox(height: 6),
        edit,
      ],
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white));
}

enum _NoticeTone { red, amber, blue }

class _Notice extends StatelessWidget {
  const _Notice({super.key, required this.tone, required this.title, required this.body});

  final _NoticeTone tone;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final (bg, line, fg, icon) = switch (tone) {
      _NoticeTone.red => (AppColors.red50, AppColors.redLine, AppColors.red600, LucideIcons.shieldAlert),
      _NoticeTone.amber => (AppColors.amber50, AppColors.amberLine, AppColors.amberInk, LucideIcons.triangleAlert),
      _NoticeTone.blue => (AppColors.blue50, AppColors.blueLine, AppColors.blue600, LucideIcons.users),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 15.5),
                ),
                const SizedBox(height: 4),
                Text(body, style: TextStyle(color: AppColors.ink2, fontSize: 13.5, height: 1.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
