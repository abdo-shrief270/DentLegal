// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'customize_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The fake consent repository serves customisation itself (fake mode and the tests); otherwise §10 over HTTP.

@ProviderFor(customizationRepository)
final customizationRepositoryProvider = CustomizationRepositoryProvider._();

/// The fake consent repository serves customisation itself (fake mode and the tests); otherwise §10 over HTTP.

final class CustomizationRepositoryProvider extends $FunctionalProvider<CustomizationRepository, CustomizationRepository, CustomizationRepository>
    with $Provider<CustomizationRepository> {
  /// The fake consent repository serves customisation itself (fake mode and the tests); otherwise §10 over HTTP.
  CustomizationRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'customizationRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$customizationRepositoryHash();

  @$internal
  @override
  $ProviderElement<CustomizationRepository> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  CustomizationRepository create(Ref ref) {
    return customizationRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CustomizationRepository value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<CustomizationRepository>(value));
  }
}

String _$customizationRepositoryHash() => r'eebaf34716726540e7735708a4a361341a84aeab';

/// The revisions of a record, newest first.

@ProviderFor(customizationRevisions)
final customizationRevisionsProvider = CustomizationRevisionsFamily._();

/// The revisions of a record, newest first.

final class CustomizationRevisionsProvider
    extends $FunctionalProvider<AsyncValue<List<CustomizationRevision>>, List<CustomizationRevision>, FutureOr<List<CustomizationRevision>>>
    with $FutureModifier<List<CustomizationRevision>>, $FutureProvider<List<CustomizationRevision>> {
  /// The revisions of a record, newest first.
  CustomizationRevisionsProvider._({required CustomizationRevisionsFamily super.from, required String super.argument})
    : super(retry: _noRetry, name: r'customizationRevisionsProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$customizationRevisionsHash();

  @override
  String toString() {
    return r'customizationRevisionsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<CustomizationRevision>> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<CustomizationRevision>> create(Ref ref) {
    final argument = this.argument as String;
    return customizationRevisions(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is CustomizationRevisionsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$customizationRevisionsHash() => r'4f6a176bd70f3323473ea87e812c4aeb87db778e';

/// The revisions of a record, newest first.

final class CustomizationRevisionsFamily extends $Family with $FunctionalFamilyOverride<FutureOr<List<CustomizationRevision>>, String> {
  CustomizationRevisionsFamily._()
    : super(retry: _noRetry, name: r'customizationRevisionsProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// The revisions of a record, newest first.

  CustomizationRevisionsProvider call(String consentId) => CustomizationRevisionsProvider._(argument: consentId, from: this);

  @override
  String toString() => r'customizationRevisionsProvider';
}

/// The current revision against revision 1 (the template text).

@ProviderFor(customizationDiff)
final customizationDiffProvider = CustomizationDiffFamily._();

/// The current revision against revision 1 (the template text).

final class CustomizationDiffProvider extends $FunctionalProvider<AsyncValue<CustomizationDiff>, CustomizationDiff, FutureOr<CustomizationDiff>>
    with $FutureModifier<CustomizationDiff>, $FutureProvider<CustomizationDiff> {
  /// The current revision against revision 1 (the template text).
  CustomizationDiffProvider._({required CustomizationDiffFamily super.from, required String super.argument})
    : super(retry: _noRetry, name: r'customizationDiffProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$customizationDiffHash();

  @override
  String toString() {
    return r'customizationDiffProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<CustomizationDiff> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<CustomizationDiff> create(Ref ref) {
    final argument = this.argument as String;
    return customizationDiff(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is CustomizationDiffProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$customizationDiffHash() => r'e3e040fd4d3fd3bfadfc49fd89d08bbaf7a62b6c';

/// The current revision against revision 1 (the template text).

final class CustomizationDiffFamily extends $Family with $FunctionalFamilyOverride<FutureOr<CustomizationDiff>, String> {
  CustomizationDiffFamily._()
    : super(retry: _noRetry, name: r'customizationDiffProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// The current revision against revision 1 (the template text).

  CustomizationDiffProvider call(String consentId) => CustomizationDiffProvider._(argument: consentId, from: this);

  @override
  String toString() => r'customizationDiffProvider';
}

/// The editor of one record. It keeps the doctor's changes as a list of §10 operations: a pending change to the same
/// block and language is updated in place rather than stacked, removing a block drops its pending edits, and an
/// unsaved additions block is edited by changing its own `add_block`.

@ProviderFor(CustomizeEditor)
final customizeEditorProvider = CustomizeEditorFamily._();

/// The editor of one record. It keeps the doctor's changes as a list of §10 operations: a pending change to the same
/// block and language is updated in place rather than stacked, removing a block drops its pending edits, and an
/// unsaved additions block is edited by changing its own `add_block`.
final class CustomizeEditorProvider extends $NotifierProvider<CustomizeEditor, CustomizeState> {
  /// The editor of one record. It keeps the doctor's changes as a list of §10 operations: a pending change to the same
  /// block and language is updated in place rather than stacked, removing a block drops its pending edits, and an
  /// unsaved additions block is edited by changing its own `add_block`.
  CustomizeEditorProvider._({required CustomizeEditorFamily super.from, required String super.argument})
    : super(retry: null, name: r'customizeEditorProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$customizeEditorHash();

  @override
  String toString() {
    return r'customizeEditorProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  CustomizeEditor create() => CustomizeEditor();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CustomizeState value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<CustomizeState>(value));
  }

  @override
  bool operator ==(Object other) {
    return other is CustomizeEditorProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$customizeEditorHash() => r'b3d2623df7aa0ed2f860f26f39261d3e3feb607e';

/// The editor of one record. It keeps the doctor's changes as a list of §10 operations: a pending change to the same
/// block and language is updated in place rather than stacked, removing a block drops its pending edits, and an
/// unsaved additions block is edited by changing its own `add_block`.

final class CustomizeEditorFamily extends $Family with $ClassFamilyOverride<CustomizeEditor, CustomizeState, CustomizeState, CustomizeState, String> {
  CustomizeEditorFamily._() : super(retry: null, name: r'customizeEditorProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// The editor of one record. It keeps the doctor's changes as a list of §10 operations: a pending change to the same
  /// block and language is updated in place rather than stacked, removing a block drops its pending edits, and an
  /// unsaved additions block is edited by changing its own `add_block`.

  CustomizeEditorProvider call(String consentId) => CustomizeEditorProvider._(argument: consentId, from: this);

  @override
  String toString() => r'customizeEditorProvider';
}

/// The editor of one record. It keeps the doctor's changes as a list of §10 operations: a pending change to the same
/// block and language is updated in place rather than stacked, removing a block drops its pending edits, and an
/// unsaved additions block is edited by changing its own `add_block`.

abstract class _$CustomizeEditor extends $Notifier<CustomizeState> {
  late final _$args = ref.$arg as String;
  String get consentId => _$args;

  CustomizeState build(String consentId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<CustomizeState, CustomizeState>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<CustomizeState, CustomizeState>, CustomizeState, Object?, Object?>;
    return element.handleCreate(ref, () => build(_$args));
  }
}
