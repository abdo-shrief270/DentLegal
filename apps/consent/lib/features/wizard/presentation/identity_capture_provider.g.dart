// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'identity_capture_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// How the wizard reads the examination sheet: the OCR capture flow.

@ProviderFor(identityCapture)
final identityCaptureProvider = IdentityCaptureProvider._();

/// How the wizard reads the examination sheet: the OCR capture flow.

final class IdentityCaptureProvider extends $FunctionalProvider<IdentityCapture, IdentityCapture, IdentityCapture> with $Provider<IdentityCapture> {
  /// How the wizard reads the examination sheet: the OCR capture flow.
  IdentityCaptureProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'identityCaptureProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$identityCaptureHash();

  @$internal
  @override
  $ProviderElement<IdentityCapture> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  IdentityCapture create(Ref ref) {
    return identityCapture(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(IdentityCapture value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<IdentityCapture>(value));
  }
}

String _$identityCaptureHash() => r'1f96e90bf44c087e54ba8a70cd70fae1b3d49130';
