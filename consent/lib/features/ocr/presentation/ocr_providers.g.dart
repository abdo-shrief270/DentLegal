// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ocr_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(ocrRepository)
final ocrRepositoryProvider = OcrRepositoryProvider._();

final class OcrRepositoryProvider extends $FunctionalProvider<OcrRepository, OcrRepository, OcrRepository> with $Provider<OcrRepository> {
  OcrRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ocrRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ocrRepositoryHash();

  @$internal
  @override
  $ProviderElement<OcrRepository> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  OcrRepository create(Ref ref) {
    return ocrRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OcrRepository value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<OcrRepository>(value));
  }
}

String _$ocrRepositoryHash() => r'ba47e32ef7a98a2b1128b0d27389273167b5d832';

@ProviderFor(sheetPicker)
final sheetPickerProvider = SheetPickerProvider._();

final class SheetPickerProvider extends $FunctionalProvider<SheetPicker, SheetPicker, SheetPicker> with $Provider<SheetPicker> {
  SheetPickerProvider._()
    : super(from: null, argument: null, retry: null, name: r'sheetPickerProvider', isAutoDispose: false, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$sheetPickerHash();

  @$internal
  @override
  $ProviderElement<SheetPicker> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  SheetPicker create(Ref ref) {
    return sheetPicker(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SheetPicker value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<SheetPicker>(value));
  }
}

String _$sheetPickerHash() => r'3565907e27fbf5df5deeae6efaec49748c1e30bf';

@ProviderFor(sheetImageProcessor)
final sheetImageProcessorProvider = SheetImageProcessorProvider._();

final class SheetImageProcessorProvider extends $FunctionalProvider<SheetImageProcessor, SheetImageProcessor, SheetImageProcessor>
    with $Provider<SheetImageProcessor> {
  SheetImageProcessorProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sheetImageProcessorProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sheetImageProcessorHash();

  @$internal
  @override
  $ProviderElement<SheetImageProcessor> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  SheetImageProcessor create(Ref ref) {
    return sheetImageProcessor(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SheetImageProcessor value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<SheetImageProcessor>(value));
  }
}

String _$sheetImageProcessorHash() => r'e0b9c1ccc48a9309003be1a1599fc49da0cd2b72';

@ProviderFor(ocrPoller)
final ocrPollerProvider = OcrPollerProvider._();

final class OcrPollerProvider extends $FunctionalProvider<OcrPoller, OcrPoller, OcrPoller> with $Provider<OcrPoller> {
  OcrPollerProvider._()
    : super(from: null, argument: null, retry: null, name: r'ocrPollerProvider', isAutoDispose: false, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$ocrPollerHash();

  @$internal
  @override
  $ProviderElement<OcrPoller> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  OcrPoller create(Ref ref) {
    return ocrPoller(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OcrPoller value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<OcrPoller>(value));
  }
}

String _$ocrPollerHash() => r'9c0359f781348f350a3ad4c61f9ab3a071fc4036';

/// The examination-sheet flow. Images live only in this state (memory) and go when the flow's screen closes.

@ProviderFor(OcrFlow)
final ocrFlowProvider = OcrFlowProvider._();

/// The examination-sheet flow. Images live only in this state (memory) and go when the flow's screen closes.
final class OcrFlowProvider extends $NotifierProvider<OcrFlow, OcrStep> {
  /// The examination-sheet flow. Images live only in this state (memory) and go when the flow's screen closes.
  OcrFlowProvider._()
    : super(from: null, argument: null, retry: null, name: r'ocrFlowProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$ocrFlowHash();

  @$internal
  @override
  OcrFlow create() => OcrFlow();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OcrStep value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<OcrStep>(value));
  }
}

String _$ocrFlowHash() => r'12f7e6b1d1f75f098dddc2b0c4bfefc7c04c1ec0';

/// The examination-sheet flow. Images live only in this state (memory) and go when the flow's screen closes.

abstract class _$OcrFlow extends $Notifier<OcrStep> {
  OcrStep build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<OcrStep, OcrStep>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<OcrStep, OcrStep>, OcrStep, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}
