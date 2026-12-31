// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'signing_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The §11 routes: the HTTP API, or in fake mode the session over the fake records (which must then be the fake).

@ProviderFor(signingRepository)
final signingRepositoryProvider = SigningRepositoryProvider._();

/// The §11 routes: the HTTP API, or in fake mode the session over the fake records (which must then be the fake).

final class SigningRepositoryProvider extends $FunctionalProvider<SigningRepository, SigningRepository, SigningRepository> with $Provider<SigningRepository> {
  /// The §11 routes: the HTTP API, or in fake mode the session over the fake records (which must then be the fake).
  SigningRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'signingRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$signingRepositoryHash();

  @$internal
  @override
  $ProviderElement<SigningRepository> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  SigningRepository create(Ref ref) {
    return signingRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SigningRepository value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<SigningRepository>(value));
  }
}

String _$signingRepositoryHash() => r'259ee1088aa876e688aa0fab1f5b5205ab8bb87e';

/// What leaving patient mode asks of the clinic user: the app lock (biometric), or their password.

@ProviderFor(staffVerifier)
final staffVerifierProvider = StaffVerifierProvider._();

/// What leaving patient mode asks of the clinic user: the app lock (biometric), or their password.

final class StaffVerifierProvider extends $FunctionalProvider<StaffVerifier, StaffVerifier, StaffVerifier> with $Provider<StaffVerifier> {
  /// What leaving patient mode asks of the clinic user: the app lock (biometric), or their password.
  StaffVerifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'staffVerifierProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$staffVerifierHash();

  @$internal
  @override
  $ProviderElement<StaffVerifier> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  StaffVerifier create(Ref ref) {
    return staffVerifier(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(StaffVerifier value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<StaffVerifier>(value));
  }
}

String _$staffVerifierHash() => r'3c5d9e961f9ee332220532eee51e058463d99c87';

/// The signing evidence for the doctor's review. Not kept once the screen is gone.

@ProviderFor(signingEvidence)
final signingEvidenceProvider = SigningEvidenceFamily._();

/// The signing evidence for the doctor's review. Not kept once the screen is gone.

final class SigningEvidenceProvider extends $FunctionalProvider<AsyncValue<SigningEvidence>, SigningEvidence, FutureOr<SigningEvidence>>
    with $FutureModifier<SigningEvidence>, $FutureProvider<SigningEvidence> {
  /// The signing evidence for the doctor's review. Not kept once the screen is gone.
  SigningEvidenceProvider._({required SigningEvidenceFamily super.from, required String super.argument})
    : super(retry: _noRetry, name: r'signingEvidenceProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$signingEvidenceHash();

  @override
  String toString() {
    return r'signingEvidenceProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<SigningEvidence> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<SigningEvidence> create(Ref ref) {
    final argument = this.argument as String;
    return signingEvidence(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is SigningEvidenceProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$signingEvidenceHash() => r'388cc0350821f94562f7f3c0bd6c36aeaeb68ee5';

/// The signing evidence for the doctor's review. Not kept once the screen is gone.

final class SigningEvidenceFamily extends $Family with $FunctionalFamilyOverride<FutureOr<SigningEvidence>, String> {
  SigningEvidenceFamily._()
    : super(retry: _noRetry, name: r'signingEvidenceProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// The signing evidence for the doctor's review. Not kept once the screen is gone.

  SigningEvidenceProvider call(String consentId) => SigningEvidenceProvider._(argument: consentId, from: this);

  @override
  String toString() => r'signingEvidenceProvider';
}
