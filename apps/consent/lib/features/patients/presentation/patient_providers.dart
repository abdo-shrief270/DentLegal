import 'package:dl_core/api/api_config.dart';

import '../../clinics/presentation/clinic_providers.dart' show dcApiClientProvider;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/fake_patient_repository.dart';
import '../data/http_patient_repository.dart';
import '../domain/patient.dart';

part 'patient_providers.g.dart';

@Riverpod(keepAlive: true)
PatientRepository patientRepository(Ref ref) => ApiConfig.useRealApi ? HttpPatientRepository(ref.watch(dcApiClientProvider)) : FakePatientRepository();

/// No automatic retries: the screens show the error and a retry button.
Duration? _noRetry(int retryCount, Object error) => null;

/// Results for a normalised query (`PatientQuery.value`), optionally of one recorded [age] (§9.2). Not kept once the
/// search screen is gone (no patient data cached on the device, plan §9.4).
@Riverpod(retry: _noRetry)
Future<List<Patient>> patientSearch(Ref ref, String query, {int? age}) => ref.watch(patientRepositoryProvider).search(query, age: age);

/// A patient's kept examination sheets (§9.4). The links last five minutes, so they are never kept: each visit to the
/// patient page asks again.
@Riverpod(retry: _noRetry)
Future<List<ExamSheet>> examSheets(Ref ref, String patientId) => ref.watch(patientRepositoryProvider).examSheets(patientId);

@Riverpod(retry: _noRetry)
Future<Patient> patient(Ref ref, String id) => ref.watch(patientRepositoryProvider).get(id);

/// What the duplicate check found, shown before a patient is created (plan §7).
sealed class DuplicateOutcome {
  const DuplicateOutcome();
}

/// The national ID already belongs to a patient: only «open this patient» is offered; a second record can't be made.
class NationalIdDuplicate extends DuplicateOutcome {
  const NationalIdDuplicate(this.patientId, [this.patient]);
  final String? patientId;
  final Patient? patient;
}

/// The file number already belongs to a patient: open it, or continue as a new patient after confirming.
class FileNoDuplicate extends DuplicateOutcome {
  const FileNoDuplicate(this.patientId, [this.patient]);
  final String? patientId;
  final Patient? patient;
}

/// Similar names, or patients with the same mobile (not unique: families may share one): shown as possible matches,
/// never linked automatically.
class PossibleMatches extends DuplicateOutcome {
  const PossibleMatches(this.patients, {this.sameMobile = const []});

  /// By name.
  final List<Patient> patients;

  /// With the same mobile, not already listed by name.
  final List<Patient> sameMobile;
}

sealed class AddPatientState {
  const AddPatientState();
}

/// The form is on screen; [error] is the last failure, if any (an `ApiError` or another exception).
class AddPatientEditing extends AddPatientState {
  const AddPatientEditing([this.error]);
  final Object? error;
}

/// The duplicate check or the creation is running.
class AddPatientBusy extends AddPatientState {
  const AddPatientBusy();
}

/// A possible duplicate is on screen for [values].
class AddPatientReview extends AddPatientState {
  const AddPatientReview(this.values, this.outcome, {this.error});
  final NewPatient values;
  final DuplicateOutcome outcome;
  final Object? error;
}

class AddPatientCreated extends AddPatientState {
  const AddPatientCreated(this.patient);
  final Patient patient;
}

/// The add-patient flow: the duplicate check (`POST /dc/patients/match`), then creation (`POST /dc/patients`), with
/// the 409s of a check that raced another device turned back into the matching outcome.
@riverpod
class AddPatientFlow extends _$AddPatientFlow {
  @override
  AddPatientState build() => const AddPatientEditing();

  PatientRepository get _repo => ref.read(patientRepositoryProvider);

  Future<void> submit(NewPatient values) async {
    state = const AddPatientBusy();
    final PatientMatch match;
    try {
      match = await _repo.match(values);
    } on Object catch (e) {
      if (ref.mounted) state = AddPatientEditing(e);
      return;
    }
    if (!ref.mounted) return;
    final outcome = switch (match) {
      PatientMatch(nationalIdMatch: final p?) => NationalIdDuplicate(p.id, p),
      PatientMatch(fileNoMatch: final p?) => FileNoDuplicate(p.id, p),
      PatientMatch(:final nameMatches, :final mobileMatches) when nameMatches.isNotEmpty || mobileMatches.isNotEmpty => PossibleMatches(
        nameMatches,
        sameMobile: [
          for (final p in mobileMatches)
            if (!nameMatches.any((n) => n.id == p.id)) p,
        ],
      ),
      _ => null,
    };
    if (outcome != null) {
      state = AddPatientReview(values, outcome);
    } else {
      await _create(values, confirmFileNo: false);
    }
  }

  /// From a file-number warning or possible matches: create the patient anyway.
  Future<void> createAnyway() async {
    final current = state;
    if (current is! AddPatientReview || current.outcome is NationalIdDuplicate) return;
    await _create(current.values, confirmFileNo: current.outcome is FileNoDuplicate, review: current);
  }

  void backToForm() => state = const AddPatientEditing();

  Future<void> _create(NewPatient values, {required bool confirmFileNo, AddPatientReview? review}) async {
    state = const AddPatientBusy();
    try {
      final created = await _repo.create(values, confirmFileNoDuplicate: confirmFileNo);
      if (!ref.mounted) return;
      ref.invalidate(patientSearchProvider);
      state = AddPatientCreated(created);
    } on PatientConflict catch (c) {
      final existing = await _tryGet(c.patientId);
      if (!ref.mounted) return;
      state = AddPatientReview(values, c.isNationalId ? NationalIdDuplicate(c.patientId, existing) : FileNoDuplicate(c.patientId, existing));
    } on Object catch (e) {
      if (!ref.mounted) return;
      state = review == null ? AddPatientEditing(e) : AddPatientReview(review.values, review.outcome, error: e);
    }
  }

  Future<Patient?> _tryGet(String? id) async {
    if (id == null) return null;
    try {
      return await _repo.get(id);
    } on Object {
      return null;
    }
  }
}
