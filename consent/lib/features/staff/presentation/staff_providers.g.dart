// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'staff_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(staffActivationRepository)
final staffActivationRepositoryProvider = StaffActivationRepositoryProvider._();

final class StaffActivationRepositoryProvider extends $FunctionalProvider<StaffActivationRepository, StaffActivationRepository, StaffActivationRepository>
    with $Provider<StaffActivationRepository> {
  StaffActivationRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'staffActivationRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$staffActivationRepositoryHash();

  @$internal
  @override
  $ProviderElement<StaffActivationRepository> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  StaffActivationRepository create(Ref ref) {
    return staffActivationRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(StaffActivationRepository value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<StaffActivationRepository>(value));
  }
}

String _$staffActivationRepositoryHash() => r'5acb00e3f2749cb5cd955ce5793853fd1c879099';
