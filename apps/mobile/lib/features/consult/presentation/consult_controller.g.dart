// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'consult_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(consultRepository)
final consultRepositoryProvider = ConsultRepositoryProvider._();

final class ConsultRepositoryProvider extends $FunctionalProvider<ConsultRepository, ConsultRepository, ConsultRepository> with $Provider<ConsultRepository> {
  ConsultRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'consultRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$consultRepositoryHash();

  @$internal
  @override
  $ProviderElement<ConsultRepository> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  ConsultRepository create(Ref ref) {
    return consultRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ConsultRepository value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<ConsultRepository>(value));
  }
}

String _$consultRepositoryHash() => r'e07badda675f499d46eb5a4dc5202d3262076867';

@ProviderFor(suggestedQuestions)
final suggestedQuestionsProvider = SuggestedQuestionsProvider._();

final class SuggestedQuestionsProvider extends $FunctionalProvider<AsyncValue<List<String>>, List<String>, FutureOr<List<String>>>
    with $FutureModifier<List<String>>, $FutureProvider<List<String>> {
  SuggestedQuestionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'suggestedQuestionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$suggestedQuestionsHash();

  @$internal
  @override
  $FutureProviderElement<List<String>> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<String>> create(Ref ref) {
    return suggestedQuestions(ref);
  }
}

String _$suggestedQuestionsHash() => r'60f77c11a92cca1fe007e8c9950bb4aeb5886e1d';

@ProviderFor(ConsultController)
final consultControllerProvider = ConsultControllerProvider._();

final class ConsultControllerProvider extends $NotifierProvider<ConsultController, ConsultState> {
  ConsultControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'consultControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$consultControllerHash();

  @$internal
  @override
  ConsultController create() => ConsultController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ConsultState value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<ConsultState>(value));
  }
}

String _$consultControllerHash() => r'31318da6097816f3817eb23f0478112324d6a0b6';

abstract class _$ConsultController extends $Notifier<ConsultState> {
  ConsultState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ConsultState, ConsultState>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<ConsultState, ConsultState>, ConsultState, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}

/// «اسأل عن قضيتك»: follow-up questions about one case, answered with its analysis. One thread per case, kept by the
/// server; an answer still being written when the screen was closed is picked up again.

@ProviderFor(CaseQuestionsController)
final caseQuestionsControllerProvider = CaseQuestionsControllerFamily._();

/// «اسأل عن قضيتك»: follow-up questions about one case, answered with its analysis. One thread per case, kept by the
/// server; an answer still being written when the screen was closed is picked up again.
final class CaseQuestionsControllerProvider extends $NotifierProvider<CaseQuestionsController, ConsultState> {
  /// «اسأل عن قضيتك»: follow-up questions about one case, answered with its analysis. One thread per case, kept by the
  /// server; an answer still being written when the screen was closed is picked up again.
  CaseQuestionsControllerProvider._({required CaseQuestionsControllerFamily super.from, required String super.argument})
    : super(retry: null, name: r'caseQuestionsControllerProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$caseQuestionsControllerHash();

  @override
  String toString() {
    return r'caseQuestionsControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  CaseQuestionsController create() => CaseQuestionsController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ConsultState value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<ConsultState>(value));
  }

  @override
  bool operator ==(Object other) {
    return other is CaseQuestionsControllerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$caseQuestionsControllerHash() => r'de62105b0356df0bfe31a30d6589d363fe8588fd';

/// «اسأل عن قضيتك»: follow-up questions about one case, answered with its analysis. One thread per case, kept by the
/// server; an answer still being written when the screen was closed is picked up again.

final class CaseQuestionsControllerFamily extends $Family with $ClassFamilyOverride<CaseQuestionsController, ConsultState, ConsultState, ConsultState, String> {
  CaseQuestionsControllerFamily._()
    : super(retry: null, name: r'caseQuestionsControllerProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// «اسأل عن قضيتك»: follow-up questions about one case, answered with its analysis. One thread per case, kept by the
  /// server; an answer still being written when the screen was closed is picked up again.

  CaseQuestionsControllerProvider call(String caseId) => CaseQuestionsControllerProvider._(argument: caseId, from: this);

  @override
  String toString() => r'caseQuestionsControllerProvider';
}

/// «اسأل عن قضيتك»: follow-up questions about one case, answered with its analysis. One thread per case, kept by the
/// server; an answer still being written when the screen was closed is picked up again.

abstract class _$CaseQuestionsController extends $Notifier<ConsultState> {
  late final _$args = ref.$arg as String;
  String get caseId => _$args;

  ConsultState build(String caseId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ConsultState, ConsultState>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<ConsultState, ConsultState>, ConsultState, Object?, Object?>;
    return element.handleCreate(ref, () => build(_$args));
  }
}
