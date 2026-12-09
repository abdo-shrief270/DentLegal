// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'theme_setting.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Light, dark or follow the phone. Kept on the device only (not a secret, not synced to the account).

@ProviderFor(ThemeSetting)
final themeSettingProvider = ThemeSettingProvider._();

/// Light, dark or follow the phone. Kept on the device only (not a secret, not synced to the account).
final class ThemeSettingProvider extends $NotifierProvider<ThemeSetting, ThemeMode> {
  /// Light, dark or follow the phone. Kept on the device only (not a secret, not synced to the account).
  ThemeSettingProvider._()
    : super(from: null, argument: null, retry: null, name: r'themeSettingProvider', isAutoDispose: false, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$themeSettingHash();

  @$internal
  @override
  ThemeSetting create() => ThemeSetting();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ThemeMode value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<ThemeMode>(value));
  }
}

String _$themeSettingHash() => r'934271b9b5c1e7675679336a2df06265f0cbf551';

/// Light, dark or follow the phone. Kept on the device only (not a secret, not synced to the account).

abstract class _$ThemeSetting extends $Notifier<ThemeMode> {
  ThemeMode build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ThemeMode, ThemeMode>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<ThemeMode, ThemeMode>, ThemeMode, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}
