import 'dart:async';

import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/access_errors.dart';
import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../patients/domain/patient.dart';
import '../../../patients/domain/patient_query.dart';
import '../../../patients/presentation/patient_providers.dart';
import '../../../patients/presentation/widgets/patient_card.dart';
import '../identity_capture_provider.dart';
import '../wizard_controller.dart';
import '../wizard_routes.dart';
import '../widgets/wizard_widgets.dart';

/// Step 1: search and pick a patient, add one, or read the examination sheet. Once chosen: the name, the last four
/// of the ID, the masked mobile, the age when known and the file number, with «تغيير», and «تم التحقق من وثيقة
/// الهوية» (sent as `id_document_checked` on create).
class PatientStep extends ConsumerStatefulWidget {
  const PatientStep({super.key});

  @override
  ConsumerState<PatientStep> createState() => _PatientStepState();
}

class _PatientStepState extends ConsumerState<PatientStep> {
  final _field = TextEditingController();
  Timer? _timer;
  PatientQuery _query = PatientQuery.parse('');
  bool _loading = false;
  Object? _error;

  @override
  void dispose() {
    _timer?.cancel();
    _field.dispose();
    super.dispose();
  }

  void _changed(String text) {
    final parsed = PatientQuery.parse(text);
    _timer?.cancel();
    if (!parsed.searchable) {
      setState(() => _query = parsed);
      return;
    }
    _timer = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _query = parsed);
    });
  }

  /// Loads [patientId] and chooses them.
  Future<void> _pick(String patientId, {String identitySource = 'manual', String? ocrJobId, bool idDocumentChecked = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await ref.read(patientRepositoryProvider).get(patientId);
      if (!mounted) return;
      ref.read(newConsentWizardProvider.notifier).selectPatient(p, identitySource: identitySource, ocrJobId: ocrJobId, idDocumentChecked: idDocumentChecked);
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addNew() async {
    final picked = await context.push<(String, bool)>(WizardRoutes.addPatient);
    if (picked != null && mounted) await _pick(picked.$1, idDocumentChecked: picked.$2);
  }

  Future<void> _readSheet() async {
    final result = await ref.read(identityCaptureProvider).capture(context);
    if (result != null && mounted) {
      await _pick(result.patientId, identitySource: result.identitySource.name, ocrJobId: result.ocrJobId, idDocumentChecked: result.idDocumentChecked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(newConsentWizardProvider);
    final wizard = ref.read(newConsentWizardProvider.notifier);
    final patient = state.patient;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHeader(title: l10n.wizardPatientTitle, intro: patient == null ? l10n.wizardPatientIntro : null),
        if (state.attempted.contains(state.step)) StepIssues(issues: state.issues(state.step)),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(errorMessage(l10n, _error!), style: TextStyle(color: AppColors.red600)),
          ),
        if (_loading) const LinearProgressIndicator(),
        if (patient != null) ...[
          SelectedPatientCard(patient: patient, identitySource: state.identitySource, onChange: state.correctionOf == null ? wizard.clearPatient : null),
          const SizedBox(height: 8),
          CheckboxListTile(
            key: const Key('wizard-id-document-checked'),
            value: state.idDocumentChecked,
            onChanged: (v) => wizard.setIdDocumentChecked(v ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(l10n.cr1IdDocumentChecked, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
            subtitle: Text(l10n.cr1WizardIdDocumentCheckedHint, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
          ),
        ] else ...[
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('wizard-patient-add'),
                  onPressed: _loading ? null : _addNew,
                  icon: const Icon(LucideIcons.userPlus, size: 18),
                  label: Text(l10n.wizardPatientAddNew, overflow: TextOverflow.ellipsis),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('wizard-patient-ocr'),
                  onPressed: _loading ? null : _readSheet,
                  icon: const Icon(LucideIcons.scanLine, size: 18),
                  label: Text(l10n.wizardPatientReadSheet, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('wizard-patient-search'),
            controller: _field,
            onChanged: _changed,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(hintText: l10n.patientSearchHint, prefixIcon: const Icon(LucideIcons.search, size: 20)),
          ),
          const SizedBox(height: 10),
          _Results(query: _query, onPick: (p) => wizard.selectPatient(p)),
        ],
      ],
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({required this.query, required this.onPick});

  final PatientQuery query;
  final ValueChanged<Patient> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (!query.searchable) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          query.type == PatientQueryType.tooShort ? l10n.patientSearchTooShort : l10n.patientSearchIdleBody,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted),
        ),
      );
    }
    final results = ref.watch(patientSearchProvider(query.value));
    return switch (results) {
      AsyncValue(:final error?, isLoading: false) => Column(
        children: [
          Text(errorMessage(l10n, error), style: TextStyle(color: AppColors.red600)),
          TextButton(onPressed: () => ref.invalidate(patientSearchProvider(query.value)), child: Text(l10n.retry)),
        ],
      ),
      AsyncValue(value: final list?, isLoading: false) when list.isEmpty => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          l10n.patientSearchEmptyTitle,
          key: const Key('wizard-patient-empty'),
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted),
        ),
      ),
      AsyncValue(value: final list?, isLoading: false) => Column(
        key: const Key('wizard-patient-results'),
        children: [
          for (final p in list) ...[PatientCard(patient: p, onTap: () => onPick(p)), const SizedBox(height: 8)],
        ],
      ),
      _ => const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

/// The chosen patient: name, ID last four, masked mobile, age, file number, how the identity was captured, and
/// «تغيير».
class SelectedPatientCard extends StatelessWidget {
  const SelectedPatientCard({super.key, required this.patient, required this.identitySource, this.onChange});

  final Patient patient;
  final String identitySource;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppCard(
      key: const Key('wizard-patient-selected'),
      borderColor: BrandColors.primary,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          PatientAvatar(name: patient.fullName, radius: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(patient.fullName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    if (patient.maskedNationalId != null) IdentifierChip(icon: LucideIcons.idCard, value: patient.maskedNationalId!),
                    if (patient.maskedMobile != null)
                      IdentifierChip(
                        key: const Key('wizard-patient-mobile'),
                        icon: patient.mobileOwner == MobileOwner.guardian ? LucideIcons.shieldUser : LucideIcons.smartphone,
                        value: patient.maskedMobile!,
                      ),
                    if (patient.age != null) AgeChip(age: patient.age!),
                    if (patient.sex != null) SexChip(key: const Key('wizard-patient-sex'), sex: patient.sex!),
                    if (patient.fileNo != null) IdentifierChip(icon: LucideIcons.folderOpen, value: patient.fileNo!),
                  ],
                ),
                const SizedBox(height: 6),
                ToneBadge(
                  identitySource == 'ocr' ? l10n.wizardIdentityOcr : l10n.wizardIdentityManual,
                  tone: identitySource == 'ocr' ? Tone.teal : Tone.gray,
                  icon: identitySource == 'ocr' ? LucideIcons.scanLine : LucideIcons.keyboard,
                ),
              ],
            ),
          ),
          if (onChange != null)
            TextButton.icon(
              key: const Key('wizard-patient-change'),
              onPressed: onChange,
              icon: const Icon(LucideIcons.repeat, size: 16),
              label: Text(l10n.wizardPatientChange),
            ),
        ],
      ),
    );
  }
}
