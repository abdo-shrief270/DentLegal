// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'entitlement_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(entitlementRepository)
final entitlementRepositoryProvider = EntitlementRepositoryProvider._();

final class EntitlementRepositoryProvider extends $FunctionalProvider<EntitlementRepository, EntitlementRepository, EntitlementRepository>
    with $Provider<EntitlementRepository> {
  EntitlementRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'entitlementRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$entitlementRepositoryHash();

  @$internal
  @override
  $ProviderElement<EntitlementRepository> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  EntitlementRepository create(Ref ref) {
    return entitlementRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EntitlementRepository value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<EntitlementRepository>(value));
  }
}

String _$entitlementRepositoryHash() => r'018494d9895181b0af0fe767fa88e6c9091e34f3';

/// Checked after every sign-in (and on retry); null while signed out.

@ProviderFor(entitlement)
final entitlementProvider = EntitlementProvider._();

/// Checked after every sign-in (and on retry); null while signed out.

final class EntitlementProvider extends $FunctionalProvider<AsyncValue<Entitlement?>, Entitlement?, FutureOr<Entitlement?>>
    with $FutureModifier<Entitlement?>, $FutureProvider<Entitlement?> {
  /// Checked after every sign-in (and on retry); null while signed out.
  EntitlementProvider._()
    : super(
        from: null,
        argument: null,
        retry: _noRetry,
        name: r'entitlementProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$entitlementHash();

  @$internal
  @override
  $FutureProviderElement<Entitlement?> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<Entitlement?> create(Ref ref) {
    return entitlement(ref);
  }
}

String _$entitlementHash() => r'19ba84de7413edd131205dce885c53247f527969';
