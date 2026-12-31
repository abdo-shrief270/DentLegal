// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'patient_mode_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The patient signing session of one record (contract §11, plan §8.2): present → read to the end → review-complete →
/// signature → tick the box → confirm, or decline. Held in memory for the screen only; the signature image is not kept
/// here once uploaded.

@ProviderFor(PatientMode)
final patientModeProvider = PatientModeFamily._();

/// The patient signing session of one record (contract §11, plan §8.2): present → read to the end → review-complete →
/// signature → tick the box → confirm, or decline. Held in memory for the screen only; the signature image is not kept
/// here once uploaded.
final class PatientModeProvider extends $NotifierProvider<PatientMode, PatientModeState> {
  /// The patient signing session of one record (contract §11, plan §8.2): present → read to the end → review-complete →
  /// signature → tick the box → confirm, or decline. Held in memory for the screen only; the signature image is not kept
  /// here once uploaded.
  PatientModeProvider._({required PatientModeFamily super.from, required String super.argument})
    : super(retry: null, name: r'patientModeProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$patientModeHash();

  @override
  String toString() {
    return r'patientModeProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  PatientMode create() => PatientMode();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PatientModeState value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<PatientModeState>(value));
  }

  @override
  bool operator ==(Object other) {
    return other is PatientModeProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$patientModeHash() => r'30280c1fe176d5355714cd2608f3f5af16ff1ed4';

/// The patient signing session of one record (contract §11, plan §8.2): present → read to the end → review-complete →
/// signature → tick the box → confirm, or decline. Held in memory for the screen only; the signature image is not kept
/// here once uploaded.

final class PatientModeFamily extends $Family with $ClassFamilyOverride<PatientMode, PatientModeState, PatientModeState, PatientModeState, String> {
  PatientModeFamily._() : super(retry: null, name: r'patientModeProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// The patient signing session of one record (contract §11, plan §8.2): present → read to the end → review-complete →
  /// signature → tick the box → confirm, or decline. Held in memory for the screen only; the signature image is not kept
  /// here once uploaded.

  PatientModeProvider call(String consentId) => PatientModeProvider._(argument: consentId, from: this);

  @override
  String toString() => r'patientModeProvider';
}

/// The patient signing session of one record (contract §11, plan §8.2): present → read to the end → review-complete →
/// signature → tick the box → confirm, or decline. Held in memory for the screen only; the signature image is not kept
/// here once uploaded.

abstract class _$PatientMode extends $Notifier<PatientModeState> {
  late final _$args = ref.$arg as String;
  String get consentId => _$args;

  PatientModeState build(String consentId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<PatientModeState, PatientModeState>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<PatientModeState, PatientModeState>, PatientModeState, Object?, Object?>;
    return element.handleCreate(ref, () => build(_$args));
  }
}
