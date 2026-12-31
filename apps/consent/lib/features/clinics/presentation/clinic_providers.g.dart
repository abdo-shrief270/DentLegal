// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'clinic_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The fake back end's clinic data (fake mode), kept for the whole run so changes stick between screens.

@ProviderFor(fakeClinicStore)
final fakeClinicStoreProvider = FakeClinicStoreProvider._();

/// The fake back end's clinic data (fake mode), kept for the whole run so changes stick between screens.

final class FakeClinicStoreProvider extends $FunctionalProvider<FakeClinicStore, FakeClinicStore, FakeClinicStore> with $Provider<FakeClinicStore> {
  /// The fake back end's clinic data (fake mode), kept for the whole run so changes stick between screens.
  FakeClinicStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'fakeClinicStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$fakeClinicStoreHash();

  @$internal
  @override
  $ProviderElement<FakeClinicStore> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  FakeClinicStore create(Ref ref) {
    return fakeClinicStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FakeClinicStore value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<FakeClinicStore>(value));
  }
}

String _$fakeClinicStoreHash() => r'49bffca83e5c9fada920e60427bdf4b9708f3b5e';

/// The shared API client with the selected clinic's headers on `/dc/*` (`X-Clinic-Id`, and `X-Doctor-Id` for an
/// employee). The interceptor goes on dl_core's one client, so every feature's `/dc/*` calls carry them; it is
/// installed when the clinic context first loads, right after sign-in, before any scoped call.

@ProviderFor(dcApiClient)
final dcApiClientProvider = DcApiClientProvider._();

/// The shared API client with the selected clinic's headers on `/dc/*` (`X-Clinic-Id`, and `X-Doctor-Id` for an
/// employee). The interceptor goes on dl_core's one client, so every feature's `/dc/*` calls carry them; it is
/// installed when the clinic context first loads, right after sign-in, before any scoped call.

final class DcApiClientProvider extends $FunctionalProvider<ApiClient, ApiClient, ApiClient> with $Provider<ApiClient> {
  /// The shared API client with the selected clinic's headers on `/dc/*` (`X-Clinic-Id`, and `X-Doctor-Id` for an
  /// employee). The interceptor goes on dl_core's one client, so every feature's `/dc/*` calls carry them; it is
  /// installed when the clinic context first loads, right after sign-in, before any scoped call.
  DcApiClientProvider._()
    : super(from: null, argument: null, retry: null, name: r'dcApiClientProvider', isAutoDispose: false, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$dcApiClientHash();

  @$internal
  @override
  $ProviderElement<ApiClient> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  ApiClient create(Ref ref) {
    return dcApiClient(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ApiClient value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<ApiClient>(value));
  }
}

String _$dcApiClientHash() => r'64cc0ce7f9ac9fc66606579d1389226efd4a20cd';

@ProviderFor(currentScopeHeaders)
final currentScopeHeadersProvider = CurrentScopeHeadersProvider._();

final class CurrentScopeHeadersProvider extends $FunctionalProvider<ScopeHeadersHolder, ScopeHeadersHolder, ScopeHeadersHolder>
    with $Provider<ScopeHeadersHolder> {
  CurrentScopeHeadersProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentScopeHeadersProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentScopeHeadersHash();

  @$internal
  @override
  $ProviderElement<ScopeHeadersHolder> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  ScopeHeadersHolder create(Ref ref) {
    return currentScopeHeaders(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ScopeHeadersHolder value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<ScopeHeadersHolder>(value));
  }
}

String _$currentScopeHeadersHash() => r'8e57e66f08b00cd027aaf8c25f3ba860af0368e4';

@ProviderFor(clinicRepository)
final clinicRepositoryProvider = ClinicRepositoryProvider._();

final class ClinicRepositoryProvider extends $FunctionalProvider<ClinicRepository, ClinicRepository, ClinicRepository> with $Provider<ClinicRepository> {
  ClinicRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'clinicRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$clinicRepositoryHash();

  @$internal
  @override
  $ProviderElement<ClinicRepository> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  ClinicRepository create(Ref ref) {
    return clinicRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ClinicRepository value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<ClinicRepository>(value));
  }
}

String _$clinicRepositoryHash() => r'65011d435bf5b49637398969486f710cb4f1d93a';

@ProviderFor(clinicSelectionStore)
final clinicSelectionStoreProvider = ClinicSelectionStoreProvider._();

final class ClinicSelectionStoreProvider extends $FunctionalProvider<ClinicSelectionStore, ClinicSelectionStore, ClinicSelectionStore>
    with $Provider<ClinicSelectionStore> {
  ClinicSelectionStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'clinicSelectionStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$clinicSelectionStoreHash();

  @$internal
  @override
  $ProviderElement<ClinicSelectionStore> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  ClinicSelectionStore create(Ref ref) {
    return clinicSelectionStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ClinicSelectionStore value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<ClinicSelectionStore>(value));
  }
}

String _$clinicSelectionStoreHash() => r'11a780c23711b64a147f2ab4407cbbe3838be78d';

@ProviderFor(ClinicSelection)
final clinicSelectionProvider = ClinicSelectionProvider._();

final class ClinicSelectionProvider extends $AsyncNotifierProvider<ClinicSelection, SelectedClinic> {
  ClinicSelectionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'clinicSelectionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$clinicSelectionHash();

  @$internal
  @override
  ClinicSelection create() => ClinicSelection();
}

String _$clinicSelectionHash() => r'9ec3729ccead58f545f2fa14cbaa8f6f91c8b866';

abstract class _$ClinicSelection extends $AsyncNotifier<SelectedClinic> {
  FutureOr<SelectedClinic> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<SelectedClinic>, SelectedClinic>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<AsyncValue<SelectedClinic>, SelectedClinic>, AsyncValue<SelectedClinic>, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}

/// `GET /dc/me/context` once signed in and entitled; null before that. A failure stays an error until retried.

@ProviderFor(clinicContext)
final clinicContextProvider = ClinicContextProvider._();

/// `GET /dc/me/context` once signed in and entitled; null before that. A failure stays an error until retried.

final class ClinicContextProvider extends $FunctionalProvider<AsyncValue<ClinicContext?>, ClinicContext?, FutureOr<ClinicContext?>>
    with $FutureModifier<ClinicContext?>, $FutureProvider<ClinicContext?> {
  /// `GET /dc/me/context` once signed in and entitled; null before that. A failure stays an error until retried.
  ClinicContextProvider._()
    : super(
        from: null,
        argument: null,
        retry: _noRetry,
        name: r'clinicContextProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$clinicContextHash();

  @$internal
  @override
  $FutureProviderElement<ClinicContext?> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<ClinicContext?> create(Ref ref) {
    return clinicContext(ref);
  }
}

String _$clinicContextHash() => r'd042e189ea6f54a182d2b37a95fc32a13e4eeb51';

/// The current [ClinicScope], or null while loading or until the user chooses.

@ProviderFor(clinicScope)
final clinicScopeProvider = ClinicScopeProvider._();

/// The current [ClinicScope], or null while loading or until the user chooses.

final class ClinicScopeProvider extends $FunctionalProvider<ClinicScope?, ClinicScope?, ClinicScope?> with $Provider<ClinicScope?> {
  /// The current [ClinicScope], or null while loading or until the user chooses.
  ClinicScopeProvider._()
    : super(from: null, argument: null, retry: null, name: r'clinicScopeProvider', isAutoDispose: false, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$clinicScopeHash();

  @$internal
  @override
  $ProviderElement<ClinicScope?> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  ClinicScope? create(Ref ref) {
    return clinicScope(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ClinicScope? value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<ClinicScope?>(value));
  }
}

String _$clinicScopeHash() => r'4b67a1b724f6817ce9e3c64cde47d892ac544f03';

@ProviderFor(clinicGate)
final clinicGateProvider = ClinicGateProvider._();

final class ClinicGateProvider extends $FunctionalProvider<ClinicGate, ClinicGate, ClinicGate> with $Provider<ClinicGate> {
  ClinicGateProvider._()
    : super(from: null, argument: null, retry: null, name: r'clinicGateProvider', isAutoDispose: false, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$clinicGateHash();

  @$internal
  @override
  $ProviderElement<ClinicGate> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  ClinicGate create(Ref ref) {
    return clinicGate(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ClinicGate value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<ClinicGate>(value));
  }
}

String _$clinicGateHash() => r'caba9739d33826bab436a17e22a35f796e62a2ca';
