// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'connectivity.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether the phone has any network (Wi-Fi, mobile data, ethernet, VPN). Having one does not prove the API is
/// reachable; a weak network still shows up as request errors, which the screens retry. Starts as online, and stays
/// online where the platform cannot tell (tests, some browsers).

@ProviderFor(online)
final onlineProvider = OnlineProvider._();

/// Whether the phone has any network (Wi-Fi, mobile data, ethernet, VPN). Having one does not prove the API is
/// reachable; a weak network still shows up as request errors, which the screens retry. Starts as online, and stays
/// online where the platform cannot tell (tests, some browsers).

final class OnlineProvider extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>> with $FutureModifier<bool>, $StreamProvider<bool> {
  /// Whether the phone has any network (Wi-Fi, mobile data, ethernet, VPN). Having one does not prove the API is
  /// reachable; a weak network still shows up as request errors, which the screens retry. Starts as online, and stays
  /// online where the platform cannot tell (tests, some browsers).
  OnlineProvider._()
    : super(from: null, argument: null, retry: null, name: r'onlineProvider', isAutoDispose: false, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$onlineHash();

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) => $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    return online(ref);
  }
}

String _$onlineHash() => r'756213d1825c716ffd21394d2995e52fc9876c39';
