// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'case_actions.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Commands on a case. Kept out of widgets so screens only render state and call these.
/// Kept alive: screens only `read` it, so an auto-disposed instance was gone by the time a request returned, and the
/// refresh after it threw "Cannot use the Ref … after it has been disposed" (the request itself had gone through).

@ProviderFor(CaseActions)
final caseActionsProvider = CaseActionsProvider._();

/// Commands on a case. Kept out of widgets so screens only render state and call these.
/// Kept alive: screens only `read` it, so an auto-disposed instance was gone by the time a request returned, and the
/// refresh after it threw "Cannot use the Ref … after it has been disposed" (the request itself had gone through).
final class CaseActionsProvider extends $NotifierProvider<CaseActions, void> {
  /// Commands on a case. Kept out of widgets so screens only render state and call these.
  /// Kept alive: screens only `read` it, so an auto-disposed instance was gone by the time a request returned, and the
  /// refresh after it threw "Cannot use the Ref … after it has been disposed" (the request itself had gone through).
  CaseActionsProvider._()
    : super(from: null, argument: null, retry: null, name: r'caseActionsProvider', isAutoDispose: false, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$caseActionsHash();

  @$internal
  @override
  CaseActions create() => CaseActions();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<void>(value));
  }
}

String _$caseActionsHash() => r'56fadbfc4d369442c8886cdd7e5d3545d484b3fb';

/// Commands on a case. Kept out of widgets so screens only render state and call these.
/// Kept alive: screens only `read` it, so an auto-disposed instance was gone by the time a request returned, and the
/// refresh after it threw "Cannot use the Ref … after it has been disposed" (the request itself had gone through).

abstract class _$CaseActions extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<void, void>, void, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}
