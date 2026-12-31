import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/patient.dart';
import 'patient_providers.dart';
import 'patient_routes.dart';
import 'widgets/duplicate_review.dart';
import 'widgets/patient_identity_form.dart';

/// Add a patient: the identity fields (§9.2), the duplicate check (plan §7), then creation. [initial] pre-fills the
/// form (from the search field); the examination-sheet reading (features/ocr) uses the same form and duplicate review.
/// With [onPicked] (the new-consent wizard), the created or existing patient is handed back instead of opened, with
/// whether «تم التحقق من وثيقة الهوية» was ticked.
class AddPatientPage extends ConsumerStatefulWidget {
  const AddPatientPage({super.key, this.initial = const NewPatient(fullName: ''), this.uncertain = const {}, this.onPicked});

  final NewPatient initial;
  final Set<PatientField> uncertain;
  final void Function(String patientId, bool idDocumentChecked)? onPicked;

  @override
  ConsumerState<AddPatientPage> createState() => _AddPatientPageState();
}

class _AddPatientPageState extends ConsumerState<AddPatientPage> {
  NewPatient? _submitted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(addPatientFlowProvider);
    final flow = ref.read(addPatientFlowProvider.notifier);
    ref.listen(addPatientFlowProvider, (_, next) {
      if (next is AddPatientCreated) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.patientCreated)));
        final onPicked = widget.onPicked;
        onPicked != null ? onPicked(next.patient.id, _submitted?.idDocumentChecked ?? false) : context.pushReplacement(PatientRoutes.patient(next.patient.id));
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
              if (error != null) ...[PatientErrorBanner(error: error), const SizedBox(height: 14)],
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
                      PatientIdentityForm(
                        initial: widget.initial,
                        uncertain: widget.uncertain,
                        fieldErrors: error == null ? const {} : patientFieldErrors(l10n, error),
                        busy: state is AddPatientBusy,
                        onSubmit: (values) {
                          _submitted = values;
                          flow.submit(values);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              if (review != null)
                DuplicateReview(
                  review: review,
                  busy: state is AddPatientBusy,
                  onOpen: (id) =>
                      widget.onPicked != null ? widget.onPicked!(id, review.values.idDocumentChecked) : context.pushReplacement(PatientRoutes.patient(id)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
