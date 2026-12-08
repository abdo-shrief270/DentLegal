// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'credits_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(creditsRepository)
final creditsRepositoryProvider = CreditsRepositoryProvider._();

final class CreditsRepositoryProvider extends $FunctionalProvider<CreditsRepository, CreditsRepository, CreditsRepository> with $Provider<CreditsRepository> {
  CreditsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'creditsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$creditsRepositoryHash();

  @$internal
  @override
  $ProviderElement<CreditsRepository> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  CreditsRepository create(Ref ref) {
    return creditsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CreditsRepository value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<CreditsRepository>(value));
  }
}

String _$creditsRepositoryHash() => r'059f249bfbe847cab630b1661194c75255dc9592';

/// Not kept alive: re-read whenever a screen showing it opens, so it reflects requests made since.

@ProviderFor(creditBalance)
final creditBalanceProvider = CreditBalanceProvider._();

/// Not kept alive: re-read whenever a screen showing it opens, so it reflects requests made since.

final class CreditBalanceProvider extends $FunctionalProvider<AsyncValue<CreditBalance>, CreditBalance, FutureOr<CreditBalance>>
    with $FutureModifier<CreditBalance>, $FutureProvider<CreditBalance> {
  /// Not kept alive: re-read whenever a screen showing it opens, so it reflects requests made since.
  CreditBalanceProvider._()
    : super(from: null, argument: null, retry: null, name: r'creditBalanceProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$creditBalanceHash();

  @$internal
  @override
  $FutureProviderElement<CreditBalance> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<CreditBalance> create(Ref ref) {
    return creditBalance(ref);
  }
}

String _$creditBalanceHash() => r'b455f02d247864a5dfd081beefb009fc554ed13b';

/// The history, newest first, one page at a time.

@ProviderFor(CreditHistory)
final creditHistoryProvider = CreditHistoryProvider._();

/// The history, newest first, one page at a time.
final class CreditHistoryProvider extends $AsyncNotifierProvider<CreditHistory, List<CreditLine>> {
  /// The history, newest first, one page at a time.
  CreditHistoryProvider._()
    : super(from: null, argument: null, retry: null, name: r'creditHistoryProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$creditHistoryHash();

  @$internal
  @override
  CreditHistory create() => CreditHistory();
}

String _$creditHistoryHash() => r'f995942cb844effebd79ae0d8e2ec6be40e659b9';

/// The history, newest first, one page at a time.

abstract class _$CreditHistory extends $AsyncNotifier<List<CreditLine>> {
  FutureOr<List<CreditLine>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<List<CreditLine>>, List<CreditLine>>;
    final element =
        ref.element as $ClassProviderElement<AnyNotifier<AsyncValue<List<CreditLine>>, List<CreditLine>>, AsyncValue<List<CreditLine>>, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}
