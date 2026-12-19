// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'consent_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(consentRepository)
final consentRepositoryProvider = ConsentRepositoryProvider._();

final class ConsentRepositoryProvider extends $FunctionalProvider<ConsentRepository, ConsentRepository, ConsentRepository> with $Provider<ConsentRepository> {
  ConsentRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'consentRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$consentRepositoryHash();

  @$internal
  @override
  $ProviderElement<ConsentRepository> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  ConsentRepository create(Ref ref) {
    return consentRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ConsentRepository value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<ConsentRepository>(value));
  }
}

String _$consentRepositoryHash() => r'991b9407b335daef502099a2b613d17e8992067f';

/// One record. Not kept once its screens are gone (no patient data cached on the device, plan §9.4).

@ProviderFor(consentDetail)
final consentDetailProvider = ConsentDetailFamily._();

/// One record. Not kept once its screens are gone (no patient data cached on the device, plan §9.4).

final class ConsentDetailProvider extends $FunctionalProvider<AsyncValue<Consent>, Consent, FutureOr<Consent>>
    with $FutureModifier<Consent>, $FutureProvider<Consent> {
  /// One record. Not kept once its screens are gone (no patient data cached on the device, plan §9.4).
  ConsentDetailProvider._({required ConsentDetailFamily super.from, required String super.argument})
    : super(retry: _noRetry, name: r'consentDetailProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$consentDetailHash();

  @override
  String toString() {
    return r'consentDetailProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Consent> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<Consent> create(Ref ref) {
    final argument = this.argument as String;
    return consentDetail(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ConsentDetailProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$consentDetailHash() => r'42b185281b99b722b879db0e0b14f235ff9a9cee';

/// One record. Not kept once its screens are gone (no patient data cached on the device, plan §9.4).

final class ConsentDetailFamily extends $Family with $FunctionalFamilyOverride<FutureOr<Consent>, String> {
  ConsentDetailFamily._() : super(retry: _noRetry, name: r'consentDetailProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// One record. Not kept once its screens are gone (no patient data cached on the device, plan §9.4).

  ConsentDetailProvider call(String id) => ConsentDetailProvider._(argument: id, from: this);

  @override
  String toString() => r'consentDetailProvider';
}

/// The composed document; each load records a `preview_opened` event on the server.

@ProviderFor(consentPreview)
final consentPreviewProvider = ConsentPreviewFamily._();

/// The composed document; each load records a `preview_opened` event on the server.

final class ConsentPreviewProvider extends $FunctionalProvider<AsyncValue<ConsentDocument>, ConsentDocument, FutureOr<ConsentDocument>>
    with $FutureModifier<ConsentDocument>, $FutureProvider<ConsentDocument> {
  /// The composed document; each load records a `preview_opened` event on the server.
  ConsentPreviewProvider._({required ConsentPreviewFamily super.from, required String super.argument})
    : super(retry: _noRetry, name: r'consentPreviewProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$consentPreviewHash();

  @override
  String toString() {
    return r'consentPreviewProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<ConsentDocument> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<ConsentDocument> create(Ref ref) {
    final argument = this.argument as String;
    return consentPreview(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ConsentPreviewProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$consentPreviewHash() => r'108f6efc85e866741bcb1503b11c1f2cca740823';

/// The composed document; each load records a `preview_opened` event on the server.

final class ConsentPreviewFamily extends $Family with $FunctionalFamilyOverride<FutureOr<ConsentDocument>, String> {
  ConsentPreviewFamily._() : super(retry: _noRetry, name: r'consentPreviewProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// The composed document; each load records a `preview_opened` event on the server.

  ConsentPreviewProvider call(String id) => ConsentPreviewProvider._(argument: id, from: this);

  @override
  String toString() => r'consentPreviewProvider';
}

/// A patient's records on the patient page (`GET /dc/patients/{patient}/consents`), newest first.

@ProviderFor(patientConsents)
final patientConsentsProvider = PatientConsentsFamily._();

/// A patient's records on the patient page (`GET /dc/patients/{patient}/consents`), newest first.

final class PatientConsentsProvider extends $FunctionalProvider<AsyncValue<List<ConsentSummary>>, List<ConsentSummary>, FutureOr<List<ConsentSummary>>>
    with $FutureModifier<List<ConsentSummary>>, $FutureProvider<List<ConsentSummary>> {
  /// A patient's records on the patient page (`GET /dc/patients/{patient}/consents`), newest first.
  PatientConsentsProvider._({required PatientConsentsFamily super.from, required String super.argument})
    : super(retry: _noRetry, name: r'patientConsentsProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$patientConsentsHash();

  @override
  String toString() {
    return r'patientConsentsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<ConsentSummary>> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<ConsentSummary>> create(Ref ref) {
    final argument = this.argument as String;
    return patientConsents(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is PatientConsentsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$patientConsentsHash() => r'bf76e6aca6a8ee8768df88e29b58b047392cd7fd';

/// A patient's records on the patient page (`GET /dc/patients/{patient}/consents`), newest first.

final class PatientConsentsFamily extends $Family with $FunctionalFamilyOverride<FutureOr<List<ConsentSummary>>, String> {
  PatientConsentsFamily._()
    : super(retry: _noRetry, name: r'patientConsentsProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// A patient's records on the patient page (`GET /dc/patients/{patient}/consents`), newest first.

  PatientConsentsProvider call(String patientId) => PatientConsentsProvider._(argument: patientId, from: this);

  @override
  String toString() => r'patientConsentsProvider';
}

/// `GET /dc/consents` for [query], following `meta.next_cursor` one page at a time.

@ProviderFor(ConsentList)
final consentListProvider = ConsentListFamily._();

/// `GET /dc/consents` for [query], following `meta.next_cursor` one page at a time.
final class ConsentListProvider extends $AsyncNotifierProvider<ConsentList, ConsentListState> {
  /// `GET /dc/consents` for [query], following `meta.next_cursor` one page at a time.
  ConsentListProvider._({required ConsentListFamily super.from, required ConsentQuery super.argument})
    : super(retry: _noRetry, name: r'consentListProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$consentListHash();

  @override
  String toString() {
    return r'consentListProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  ConsentList create() => ConsentList();

  @override
  bool operator ==(Object other) {
    return other is ConsentListProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$consentListHash() => r'06a61efee0d4862649a6e3cc7eabf9243e4be490';

/// `GET /dc/consents` for [query], following `meta.next_cursor` one page at a time.

final class ConsentListFamily extends $Family
    with $ClassFamilyOverride<ConsentList, AsyncValue<ConsentListState>, ConsentListState, FutureOr<ConsentListState>, ConsentQuery> {
  ConsentListFamily._() : super(retry: _noRetry, name: r'consentListProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// `GET /dc/consents` for [query], following `meta.next_cursor` one page at a time.

  ConsentListProvider call(ConsentQuery query) => ConsentListProvider._(argument: query, from: this);

  @override
  String toString() => r'consentListProvider';
}

/// `GET /dc/consents` for [query], following `meta.next_cursor` one page at a time.

abstract class _$ConsentList extends $AsyncNotifier<ConsentListState> {
  late final _$args = ref.$arg as ConsentQuery;
  ConsentQuery get query => _$args;

  FutureOr<ConsentListState> build(ConsentQuery query);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<ConsentListState>, ConsentListState>;
    final element =
        ref.element as $ClassProviderElement<AnyNotifier<AsyncValue<ConsentListState>, ConsentListState>, AsyncValue<ConsentListState>, Object?, Object?>;
    return element.handleCreate(ref, () => build(_$args));
  }
}
