// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'core_config.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(coreConfig)
final coreConfigProvider = CoreConfigProvider._();

final class CoreConfigProvider extends $FunctionalProvider<CoreConfig, CoreConfig, CoreConfig> with $Provider<CoreConfig> {
  CoreConfigProvider._()
    : super(from: null, argument: null, retry: null, name: r'coreConfigProvider', isAutoDispose: false, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$coreConfigHash();

  @$internal
  @override
  $ProviderElement<CoreConfig> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  CoreConfig create(Ref ref) {
    return coreConfig(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CoreConfig value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<CoreConfig>(value));
  }
}

String _$coreConfigHash() => r'fbb4a7448bd0ae25e0663ecfa75faea093f20ab7';
