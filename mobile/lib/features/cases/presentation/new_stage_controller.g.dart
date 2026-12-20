// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'new_stage_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// «إضافة مرحلة»: creates the stage (once), uploads its documents, then starts its analysis, like the case wizard.

@ProviderFor(NewStageController)
final newStageControllerProvider = NewStageControllerFamily._();

/// «إضافة مرحلة»: creates the stage (once), uploads its documents, then starts its analysis, like the case wizard.
final class NewStageControllerProvider extends $NotifierProvider<NewStageController, NewStageState> {
  /// «إضافة مرحلة»: creates the stage (once), uploads its documents, then starts its analysis, like the case wizard.
  NewStageControllerProvider._({required NewStageControllerFamily super.from, required String super.argument})
    : super(retry: null, name: r'newStageControllerProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$newStageControllerHash();

  @override
  String toString() {
    return r'newStageControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  NewStageController create() => NewStageController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NewStageState value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<NewStageState>(value));
  }

  @override
  bool operator ==(Object other) {
    return other is NewStageControllerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$newStageControllerHash() => r'4133ef675657a118d2c0f6f432b66d9532cf9172';

/// «إضافة مرحلة»: creates the stage (once), uploads its documents, then starts its analysis, like the case wizard.

final class NewStageControllerFamily extends $Family with $ClassFamilyOverride<NewStageController, NewStageState, NewStageState, NewStageState, String> {
  NewStageControllerFamily._()
    : super(retry: null, name: r'newStageControllerProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// «إضافة مرحلة»: creates the stage (once), uploads its documents, then starts its analysis, like the case wizard.

  NewStageControllerProvider call(String caseId) => NewStageControllerProvider._(argument: caseId, from: this);

  @override
  String toString() => r'newStageControllerProvider';
}

/// «إضافة مرحلة»: creates the stage (once), uploads its documents, then starts its analysis, like the case wizard.

abstract class _$NewStageController extends $Notifier<NewStageState> {
  late final _$args = ref.$arg as String;
  String get caseId => _$args;

  NewStageState build(String caseId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<NewStageState, NewStageState>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<NewStageState, NewStageState>, NewStageState, Object?, Object?>;
    return element.handleCreate(ref, () => build(_$args));
  }
}
