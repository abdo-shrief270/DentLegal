// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lifecycle_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The §12 routes after signing: the HTTP API, or in fake mode the fake records (which must then be the fake).

@ProviderFor(lifecycleRepository)
final lifecycleRepositoryProvider = LifecycleRepositoryProvider._();

/// The §12 routes after signing: the HTTP API, or in fake mode the fake records (which must then be the fake).

final class LifecycleRepositoryProvider extends $FunctionalProvider<ConsentLifecycleRepository, ConsentLifecycleRepository, ConsentLifecycleRepository>
    with $Provider<ConsentLifecycleRepository> {
  /// The §12 routes after signing: the HTTP API, or in fake mode the fake records (which must then be the fake).
  LifecycleRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lifecycleRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lifecycleRepositoryHash();

  @$internal
  @override
  $ProviderElement<ConsentLifecycleRepository> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  ConsentLifecycleRepository create(Ref ref) {
    return lifecycleRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ConsentLifecycleRepository value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<ConsentLifecycleRepository>(value));
  }
}

String _$lifecycleRepositoryHash() => r'928d66c596b2d189a2e44ac10425000f5f6cffb8';

/// Opens or shares a downloaded file. Overridden in tests.

@ProviderFor(fileOpener)
final fileOpenerProvider = FileOpenerProvider._();

/// Opens or shares a downloaded file. Overridden in tests.

final class FileOpenerProvider extends $FunctionalProvider<FileOpener, FileOpener, FileOpener> with $Provider<FileOpener> {
  /// Opens or shares a downloaded file. Overridden in tests.
  FileOpenerProvider._()
    : super(from: null, argument: null, retry: null, name: r'fileOpenerProvider', isAutoDispose: false, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$fileOpenerHash();

  @$internal
  @override
  $ProviderElement<FileOpener> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  FileOpener create(Ref ref) {
    return fileOpener(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FileOpener value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<FileOpener>(value));
  }
}

String _$fileOpenerHash() => r'83a35716f7d43578b5e1bac8c4e9ba39cf4a8071';

/// `GET …/document`: the text of any status, without a preview event; the snapshot once signed. Not kept once the
/// screen is gone.

@ProviderFor(consentDocument)
final consentDocumentProvider = ConsentDocumentFamily._();

/// `GET …/document`: the text of any status, without a preview event; the snapshot once signed. Not kept once the
/// screen is gone.

final class ConsentDocumentProvider extends $FunctionalProvider<AsyncValue<ConsentDocument>, ConsentDocument, FutureOr<ConsentDocument>>
    with $FutureModifier<ConsentDocument>, $FutureProvider<ConsentDocument> {
  /// `GET …/document`: the text of any status, without a preview event; the snapshot once signed. Not kept once the
  /// screen is gone.
  ConsentDocumentProvider._({required ConsentDocumentFamily super.from, required String super.argument})
    : super(retry: _noRetry, name: r'consentDocumentProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$consentDocumentHash();

  @override
  String toString() {
    return r'consentDocumentProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<ConsentDocument> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<ConsentDocument> create(Ref ref) {
    final argument = this.argument as String;
    return consentDocument(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ConsentDocumentProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$consentDocumentHash() => r'bc61d5ab38cab50b799fb0b05662564564b95052';

/// `GET …/document`: the text of any status, without a preview event; the snapshot once signed. Not kept once the
/// screen is gone.

final class ConsentDocumentFamily extends $Family with $FunctionalFamilyOverride<FutureOr<ConsentDocument>, String> {
  ConsentDocumentFamily._()
    : super(retry: _noRetry, name: r'consentDocumentProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// `GET …/document`: the text of any status, without a preview event; the snapshot once signed. Not kept once the
  /// screen is gone.

  ConsentDocumentProvider call(String consentId) => ConsentDocumentProvider._(argument: consentId, from: this);

  @override
  String toString() => r'consentDocumentProvider';
}

/// `GET …/verification`: the stored PDF hashed again on the server, each time it is asked.

@ProviderFor(consentVerification)
final consentVerificationProvider = ConsentVerificationFamily._();

/// `GET …/verification`: the stored PDF hashed again on the server, each time it is asked.

final class ConsentVerificationProvider extends $FunctionalProvider<AsyncValue<ConsentVerification>, ConsentVerification, FutureOr<ConsentVerification>>
    with $FutureModifier<ConsentVerification>, $FutureProvider<ConsentVerification> {
  /// `GET …/verification`: the stored PDF hashed again on the server, each time it is asked.
  ConsentVerificationProvider._({required ConsentVerificationFamily super.from, required String super.argument})
    : super(retry: _noRetry, name: r'consentVerificationProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$consentVerificationHash();

  @override
  String toString() {
    return r'consentVerificationProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<ConsentVerification> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<ConsentVerification> create(Ref ref) {
    final argument = this.argument as String;
    return consentVerification(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ConsentVerificationProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$consentVerificationHash() => r'285f0cd0af372bb6d37ff9dfb8e1a455e1cba43a';

/// `GET …/verification`: the stored PDF hashed again on the server, each time it is asked.

final class ConsentVerificationFamily extends $Family with $FunctionalFamilyOverride<FutureOr<ConsentVerification>, String> {
  ConsentVerificationFamily._()
    : super(retry: _noRetry, name: r'consentVerificationProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// `GET …/verification`: the stored PDF hashed again on the server, each time it is asked.

  ConsentVerificationProvider call(String consentId) => ConsentVerificationProvider._(argument: consentId, from: this);

  @override
  String toString() => r'consentVerificationProvider';
}
