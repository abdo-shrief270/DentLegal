// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dictation_engine.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(dictationEngine)
final dictationEngineProvider = DictationEngineProvider._();

final class DictationEngineProvider extends $FunctionalProvider<DictationEngine, DictationEngine, DictationEngine> with $Provider<DictationEngine> {
  DictationEngineProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dictationEngineProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dictationEngineHash();

  @$internal
  @override
  $ProviderElement<DictationEngine> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  DictationEngine create(Ref ref) {
    return dictationEngine(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DictationEngine value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<DictationEngine>(value));
  }
}

String _$dictationEngineHash() => r'4119cf8effd5dd7f46c3f18a32baafe31aaabc3a';

/// The language picked on the mic's toggle, shared by every field for the session. Arabic by default.

@ProviderFor(DictationLanguageSetting)
final dictationLanguageSettingProvider = DictationLanguageSettingProvider._();

/// The language picked on the mic's toggle, shared by every field for the session. Arabic by default.
final class DictationLanguageSettingProvider extends $NotifierProvider<DictationLanguageSetting, DictationLanguage> {
  /// The language picked on the mic's toggle, shared by every field for the session. Arabic by default.
  DictationLanguageSettingProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dictationLanguageSettingProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dictationLanguageSettingHash();

  @$internal
  @override
  DictationLanguageSetting create() => DictationLanguageSetting();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DictationLanguage value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<DictationLanguage>(value));
  }
}

String _$dictationLanguageSettingHash() => r'6ebca36f1648c4917afef43e03a8edac522f44a2';

/// The language picked on the mic's toggle, shared by every field for the session. Arabic by default.

abstract class _$DictationLanguageSetting extends $Notifier<DictationLanguage> {
  DictationLanguage build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DictationLanguage, DictationLanguage>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<DictationLanguage, DictationLanguage>, DictationLanguage, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}
