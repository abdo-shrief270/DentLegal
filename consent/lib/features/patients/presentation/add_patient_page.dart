import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/patient.dart';
import 'patient_providers.dart';
import 'patient_routes.dart';
import 'widgets/patient_card.dart';
import 'widgets/patient_identity_form.dart';

/// Add a patient: the three fields, the duplicate check (plan §7), then creation. [initial] and [uncertain] are how
/// the examination-sheet reading will hand over its values later.
class AddPatientPage extends ConsumerStatefulWidget {
  const AddPatientPage({super.key, this.initial = const NewPatient(fullName: ''), this.uncertain = const {}});

  final NewPatient initial;
  final Set<PatientField> uncertain;

  @override
  ConsumerState<AddPatientPage> createState() => _AddPatientPageState();
}

class _AddPatientPageState extends ConsumerState<AddPatientPage> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(addPatientFlowProvider);
    final flow = ref.read(addPatientFlowProvider.notifier);
    ref.listen(addPatientFlowProvider, (_, next) {
      if (next is AddPatientCreated) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.patientCreated)));
        context.pushReplacement(PatientRoutes.patient(next.patient.id));
      }
    });

    final review = state is AddPatientReview ? state : null;
    final error = switch (state) {
      AddPatientEditing(:final error) => error,
      AddPatientReview(:final error) => error,
      _ => null,
    };
    return ScreenGuard(
      child: Scaffold(
        appBar: AppBar(title: Text(review == null ? l10n.patientAddTitle : l10n.patientDuplicateCheckTitle)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
            children: [
              if (error != null) ...[_ErrorBanner(error: error), const SizedBox(height: 14)],
              // The form stays mounted under the review, so going back keeps what was typed and touched.
              Offstage(
                offstage: review != null,
                child: TickerMode(
                  enabled: review == null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l10n.patientAddIntro, style: TextStyle(color: AppColors.muted)),
                      const SizedBox(height: 18),
                      PatientIdentityForm(initial: widget.initial, uncertain: widget.uncertain, busy: state is AddPatientBusy, onSubmit: flow.submit),
                    ],
                  ),
                ),
              ),
              if (review != null) _Review(review: review, busy: state is AddPatientBusy),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.error});

  final AddPatientError error;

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
          Icon(error == AddPatientError.offline ? LucideIcons.wifiOff : LucideIcons.circleAlert, color: AppColors.red600, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(error == AddPatientError.offline ? l10n.patientErrorOffline : l10n.errorUnexpected, style: TextStyle(color: AppColors.red600)),
          ),
        ],
      ),
    );
  }
}

/// One of the three outcomes of the duplicate check.
class _Review extends ConsumerWidget {
  const _Review({required this.review, required this.busy});

  final AddPatientReview review;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final flow = ref.read(addPatientFlowProvider.notifier);
    void open(String id) => context.pushReplacement(PatientRoutes.patient(id));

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
      PossibleMatches(:final patients) => [
        _Notice(key: const Key('patient-outcome-names'), tone: _NoticeTone.blue, title: l10n.patientPossibleTitle, body: l10n.patientPossibleBody),
        const SizedBox(height: 14),
        for (final p in patients) ...[PatientCard(patient: p, onTap: busy ? null : () => open(p.id)), const SizedBox(height: 10)],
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
