// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'nda_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(ndaRepository)
final ndaRepositoryProvider = NdaRepositoryProvider._();

final class NdaRepositoryProvider extends $FunctionalProvider<NdaRepository, NdaRepository, NdaRepository> with $Provider<NdaRepository> {
  NdaRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ndaRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ndaRepositoryHash();

  @$internal
  @override
  $ProviderElement<NdaRepository> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  NdaRepository create(Ref ref) {
    return ndaRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NdaRepository value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<NdaRepository>(value));
  }
}

String _$ndaRepositoryHash() => r'0eceda31f829750e6b3dd3de72ba003321ab65f1';

/// Not kept alive: re-read whenever a screen showing it opens.

@ProviderFor(ndaStatus)
final ndaStatusProvider = NdaStatusProvider._();

/// Not kept alive: re-read whenever a screen showing it opens.

final class NdaStatusProvider extends $FunctionalProvider<AsyncValue<NdaStatus>, NdaStatus, FutureOr<NdaStatus>>
    with $FutureModifier<NdaStatus>, $FutureProvider<NdaStatus> {
  /// Not kept alive: re-read whenever a screen showing it opens.
  NdaStatusProvider._()
    : super(from: null, argument: null, retry: null, name: r'ndaStatusProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$ndaStatusHash();

  @$internal
  @override
  $FutureProviderElement<NdaStatus> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<NdaStatus> create(Ref ref) {
    return ndaStatus(ref);
  }
}

String _$ndaStatusHash() => r'b9832296da08e974b4ca3c9ed3ecad06991b3939';
