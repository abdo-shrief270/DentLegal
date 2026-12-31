// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'clinic_data_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The management screens' data, per clinic; reloaded after each change.

@ProviderFor(clinicDetails)
final clinicDetailsProvider = ClinicDetailsFamily._();

/// The management screens' data, per clinic; reloaded after each change.

final class ClinicDetailsProvider extends $FunctionalProvider<AsyncValue<Clinic>, Clinic, FutureOr<Clinic>>
    with $FutureModifier<Clinic>, $FutureProvider<Clinic> {
  /// The management screens' data, per clinic; reloaded after each change.
  ClinicDetailsProvider._({required ClinicDetailsFamily super.from, required String super.argument})
    : super(retry: null, name: r'clinicDetailsProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$clinicDetailsHash();

  @override
  String toString() {
    return r'clinicDetailsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Clinic> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<Clinic> create(Ref ref) {
    final argument = this.argument as String;
    return clinicDetails(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ClinicDetailsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$clinicDetailsHash() => r'25ea8ad4384d4edb1a44d01783664e6d3b1c40d0';

/// The management screens' data, per clinic; reloaded after each change.

final class ClinicDetailsFamily extends $Family with $FunctionalFamilyOverride<FutureOr<Clinic>, String> {
  ClinicDetailsFamily._() : super(retry: null, name: r'clinicDetailsProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// The management screens' data, per clinic; reloaded after each change.

  ClinicDetailsProvider call(String clinicId) => ClinicDetailsProvider._(argument: clinicId, from: this);

  @override
  String toString() => r'clinicDetailsProvider';
}

@ProviderFor(clinicBranding)
final clinicBrandingProvider = ClinicBrandingFamily._();

final class ClinicBrandingProvider extends $FunctionalProvider<AsyncValue<ClinicBranding>, ClinicBranding, FutureOr<ClinicBranding>>
    with $FutureModifier<ClinicBranding>, $FutureProvider<ClinicBranding> {
  ClinicBrandingProvider._({required ClinicBrandingFamily super.from, required String super.argument})
    : super(retry: null, name: r'clinicBrandingProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$clinicBrandingHash();

  @override
  String toString() {
    return r'clinicBrandingProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<ClinicBranding> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<ClinicBranding> create(Ref ref) {
    final argument = this.argument as String;
    return clinicBranding(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ClinicBrandingProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$clinicBrandingHash() => r'e209172378dda65562c5a27249bc781f03abbbc1';

final class ClinicBrandingFamily extends $Family with $FunctionalFamilyOverride<FutureOr<ClinicBranding>, String> {
  ClinicBrandingFamily._() : super(retry: null, name: r'clinicBrandingProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  ClinicBrandingProvider call(String clinicId) => ClinicBrandingProvider._(argument: clinicId, from: this);

  @override
  String toString() => r'clinicBrandingProvider';
}

@ProviderFor(clinicMembers)
final clinicMembersProvider = ClinicMembersFamily._();

final class ClinicMembersProvider extends $FunctionalProvider<AsyncValue<List<ClinicMember>>, List<ClinicMember>, FutureOr<List<ClinicMember>>>
    with $FutureModifier<List<ClinicMember>>, $FutureProvider<List<ClinicMember>> {
  ClinicMembersProvider._({required ClinicMembersFamily super.from, required String super.argument})
    : super(retry: null, name: r'clinicMembersProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$clinicMembersHash();

  @override
  String toString() {
    return r'clinicMembersProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<ClinicMember>> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<ClinicMember>> create(Ref ref) {
    final argument = this.argument as String;
    return clinicMembers(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ClinicMembersProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$clinicMembersHash() => r'5e432347f9ead9e1673f862c3c85b4a9670f7786';

final class ClinicMembersFamily extends $Family with $FunctionalFamilyOverride<FutureOr<List<ClinicMember>>, String> {
  ClinicMembersFamily._() : super(retry: null, name: r'clinicMembersProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  ClinicMembersProvider call(String clinicId) => ClinicMembersProvider._(argument: clinicId, from: this);

  @override
  String toString() => r'clinicMembersProvider';
}

@ProviderFor(clinicGrants)
final clinicGrantsProvider = ClinicGrantsFamily._();

final class ClinicGrantsProvider extends $FunctionalProvider<AsyncValue<List<StaffGrant>>, List<StaffGrant>, FutureOr<List<StaffGrant>>>
    with $FutureModifier<List<StaffGrant>>, $FutureProvider<List<StaffGrant>> {
  ClinicGrantsProvider._({required ClinicGrantsFamily super.from, required String super.argument})
    : super(retry: null, name: r'clinicGrantsProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$clinicGrantsHash();

  @override
  String toString() {
    return r'clinicGrantsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<StaffGrant>> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<StaffGrant>> create(Ref ref) {
    final argument = this.argument as String;
    return clinicGrants(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ClinicGrantsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$clinicGrantsHash() => r'b398e4d766f57b1dc8743cf973adad1b14a90533';

final class ClinicGrantsFamily extends $Family with $FunctionalFamilyOverride<FutureOr<List<StaffGrant>>, String> {
  ClinicGrantsFamily._() : super(retry: null, name: r'clinicGrantsProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  ClinicGrantsProvider call(String clinicId) => ClinicGrantsProvider._(argument: clinicId, from: this);

  @override
  String toString() => r'clinicGrantsProvider';
}
