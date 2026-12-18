// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'locale_setting.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Arabic (the default, right to left) or English (left to right). Kept on the device like dl_core's theme setting,
/// under `<keyPrefix>.locale` (`consent.locale`).

@ProviderFor(LocaleSetting)
final localeSettingProvider = LocaleSettingProvider._();

/// Arabic (the default, right to left) or English (left to right). Kept on the device like dl_core's theme setting,
/// under `<keyPrefix>.locale` (`consent.locale`).
final class LocaleSettingProvider extends $NotifierProvider<LocaleSetting, Locale> {
  /// Arabic (the default, right to left) or English (left to right). Kept on the device like dl_core's theme setting,
  /// under `<keyPrefix>.locale` (`consent.locale`).
  LocaleSettingProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'localeSettingProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$localeSettingHash();

  @$internal
  @override
  LocaleSetting create() => LocaleSetting();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Locale value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<Locale>(value));
  }
}

String _$localeSettingHash() => r'a556c7634d4b58920771f03daf1c45fcfd571ab4';

/// Arabic (the default, right to left) or English (left to right). Kept on the device like dl_core's theme setting,
/// under `<keyPrefix>.locale` (`consent.locale`).

abstract class _$LocaleSetting extends $Notifier<Locale> {
  Locale build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<Locale, Locale>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<Locale, Locale>, Locale, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}
