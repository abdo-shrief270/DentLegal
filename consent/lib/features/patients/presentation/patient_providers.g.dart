// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'patient_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(patientRepository)
final patientRepositoryProvider = PatientRepositoryProvider._();

final class PatientRepositoryProvider extends $FunctionalProvider<PatientRepository, PatientRepository, PatientRepository> with $Provider<PatientRepository> {
  PatientRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'patientRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$patientRepositoryHash();

  @$internal
  @override
  $ProviderElement<PatientRepository> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  PatientRepository create(Ref ref) {
    return patientRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PatientRepository value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<PatientRepository>(value));
  }
}

String _$patientRepositoryHash() => r'4bd0215721dfa3112db321dd6824961a0737c786';

/// Results for a normalised query (`PatientQuery.value`), optionally of one recorded [age] (§9.2). Not kept once the
/// search screen is gone (no patient data cached on the device, plan §9.4).

@ProviderFor(patientSearch)
final patientSearchProvider = PatientSearchFamily._();

/// Results for a normalised query (`PatientQuery.value`), optionally of one recorded [age] (§9.2). Not kept once the
/// search screen is gone (no patient data cached on the device, plan §9.4).

final class PatientSearchProvider extends $FunctionalProvider<AsyncValue<List<Patient>>, List<Patient>, FutureOr<List<Patient>>>
    with $FutureModifier<List<Patient>>, $FutureProvider<List<Patient>> {
  /// Results for a normalised query (`PatientQuery.value`), optionally of one recorded [age] (§9.2). Not kept once the
  /// search screen is gone (no patient data cached on the device, plan §9.4).
  PatientSearchProvider._({required PatientSearchFamily super.from, required (String, {int? age}) super.argument})
    : super(retry: _noRetry, name: r'patientSearchProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$patientSearchHash();

  @override
  String toString() {
    return r'patientSearchProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<List<Patient>> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<Patient>> create(Ref ref) {
    final argument = this.argument as (String, {int? age});
    return patientSearch(ref, argument.$1, age: argument.age);
  }

  @override
  bool operator ==(Object other) {
    return other is PatientSearchProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$patientSearchHash() => r'aff65d77b6365ca6be9516366510464652a9a1f8';

/// Results for a normalised query (`PatientQuery.value`), optionally of one recorded [age] (§9.2). Not kept once the
/// search screen is gone (no patient data cached on the device, plan §9.4).

final class PatientSearchFamily extends $Family with $FunctionalFamilyOverride<FutureOr<List<Patient>>, (String, {int? age})> {
  PatientSearchFamily._() : super(retry: _noRetry, name: r'patientSearchProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// Results for a normalised query (`PatientQuery.value`), optionally of one recorded [age] (§9.2). Not kept once the
  /// search screen is gone (no patient data cached on the device, plan §9.4).

  PatientSearchProvider call(String query, {int? age}) => PatientSearchProvider._(argument: (query, age: age), from: this);

  @override
  String toString() => r'patientSearchProvider';
}

/// A patient's kept examination sheets (§9.4). The links last five minutes, so they are never kept: each visit to the
/// patient page asks again.

@ProviderFor(examSheets)
final examSheetsProvider = ExamSheetsFamily._();

/// A patient's kept examination sheets (§9.4). The links last five minutes, so they are never kept: each visit to the
/// patient page asks again.

final class ExamSheetsProvider extends $FunctionalProvider<AsyncValue<List<ExamSheet>>, List<ExamSheet>, FutureOr<List<ExamSheet>>>
    with $FutureModifier<List<ExamSheet>>, $FutureProvider<List<ExamSheet>> {
  /// A patient's kept examination sheets (§9.4). The links last five minutes, so they are never kept: each visit to the
  /// patient page asks again.
  ExamSheetsProvider._({required ExamSheetsFamily super.from, required String super.argument})
    : super(retry: _noRetry, name: r'examSheetsProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$examSheetsHash();

  @override
  String toString() {
    return r'examSheetsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<ExamSheet>> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<ExamSheet>> create(Ref ref) {
    final argument = this.argument as String;
    return examSheets(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ExamSheetsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$examSheetsHash() => r'c8bbd6065489bbf0d795c7894dcc6e3971b47567';

/// A patient's kept examination sheets (§9.4). The links last five minutes, so they are never kept: each visit to the
/// patient page asks again.

final class ExamSheetsFamily extends $Family with $FunctionalFamilyOverride<FutureOr<List<ExamSheet>>, String> {
  ExamSheetsFamily._() : super(retry: _noRetry, name: r'examSheetsProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// A patient's kept examination sheets (§9.4). The links last five minutes, so they are never kept: each visit to the
  /// patient page asks again.

  ExamSheetsProvider call(String patientId) => ExamSheetsProvider._(argument: patientId, from: this);

  @override
  String toString() => r'examSheetsProvider';
}

@ProviderFor(patient)
final patientProvider = PatientFamily._();

final class PatientProvider extends $FunctionalProvider<AsyncValue<Patient>, Patient, FutureOr<Patient>>
    with $FutureModifier<Patient>, $FutureProvider<Patient> {
  PatientProvider._({required PatientFamily super.from, required String super.argument})
    : super(retry: _noRetry, name: r'patientProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$patientHash();

  @override
  String toString() {
    return r'patientProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Patient> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<Patient> create(Ref ref) {
    final argument = this.argument as String;
    return patient(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is PatientProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$patientHash() => r'e672e4afff7883448a0dda5a4908a23f0f1a1af2';

final class PatientFamily extends $Family with $FunctionalFamilyOverride<FutureOr<Patient>, String> {
  PatientFamily._() : super(retry: _noRetry, name: r'patientProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  PatientProvider call(String id) => PatientProvider._(argument: id, from: this);

  @override
  String toString() => r'patientProvider';
}

/// The add-patient flow: the duplicate check (`POST /dc/patients/match`), then creation (`POST /dc/patients`), with
/// the 409s of a check that raced another device turned back into the matching outcome.

@ProviderFor(AddPatientFlow)
final addPatientFlowProvider = AddPatientFlowProvider._();

/// The add-patient flow: the duplicate check (`POST /dc/patients/match`), then creation (`POST /dc/patients`), with
/// the 409s of a check that raced another device turned back into the matching outcome.
final class AddPatientFlowProvider extends $NotifierProvider<AddPatientFlow, AddPatientState> {
  /// The add-patient flow: the duplicate check (`POST /dc/patients/match`), then creation (`POST /dc/patients`), with
  /// the 409s of a check that raced another device turned back into the matching outcome.
  AddPatientFlowProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'addPatientFlowProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$addPatientFlowHash();

  @$internal
  @override
  AddPatientFlow create() => AddPatientFlow();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AddPatientState value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<AddPatientState>(value));
  }
}

String _$addPatientFlowHash() => r'68ba69b4f668cf923eea341b7517a0659b1fa2ca';

/// The add-patient flow: the duplicate check (`POST /dc/patients/match`), then creation (`POST /dc/patients`), with
/// the 409s of a check that raced another device turned back into the matching outcome.

abstract class _$AddPatientFlow extends $Notifier<AddPatientState> {
  AddPatientState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AddPatientState, AddPatientState>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<AddPatientState, AddPatientState>, AddPatientState, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}
