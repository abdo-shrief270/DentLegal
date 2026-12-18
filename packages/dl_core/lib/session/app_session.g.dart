// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_session.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Must be overridden in the app's root container, e.g. `appSessionProvider.overrideWith(MyAuthSession.new)`.

@ProviderFor(appSession)
final appSessionProvider = AppSessionProvider._();

/// Must be overridden in the app's root container, e.g. `appSessionProvider.overrideWith(MyAuthSession.new)`.

final class AppSessionProvider extends $FunctionalProvider<AppSession, AppSession, AppSession> with $Provider<AppSession> {
  /// Must be overridden in the app's root container, e.g. `appSessionProvider.overrideWith(MyAuthSession.new)`.
  AppSessionProvider._()
    : super(from: null, argument: null, retry: null, name: r'appSessionProvider', isAutoDispose: false, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$appSessionHash();

  @$internal
  @override
  $ProviderElement<AppSession> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  AppSession create(Ref ref) {
    return appSession(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppSession value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<AppSession>(value));
  }
}

String _$appSessionHash() => r'c7ff85d7de78f30d716bdf5eb6a4b7cf202d853b';
