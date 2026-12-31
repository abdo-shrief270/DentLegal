// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'library_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(libraryRepository)
final libraryRepositoryProvider = LibraryRepositoryProvider._();

final class LibraryRepositoryProvider extends $FunctionalProvider<LibraryRepository, LibraryRepository, LibraryRepository> with $Provider<LibraryRepository> {
  LibraryRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'libraryRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$libraryRepositoryHash();

  @$internal
  @override
  $ProviderElement<LibraryRepository> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  LibraryRepository create(Ref ref) {
    return libraryRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LibraryRepository value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<LibraryRepository>(value));
  }
}

String _$libraryRepositoryHash() => r'f6e6c5f0dbcb077aec033b0988a43ac102a83a3b';

@ProviderFor(specialties)
final specialtiesProvider = SpecialtiesProvider._();

final class SpecialtiesProvider extends $FunctionalProvider<AsyncValue<List<Specialty>>, List<Specialty>, FutureOr<List<Specialty>>>
    with $FutureModifier<List<Specialty>>, $FutureProvider<List<Specialty>> {
  SpecialtiesProvider._()
    : super(
        from: null,
        argument: null,
        retry: _noRetry,
        name: r'specialtiesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$specialtiesHash();

  @$internal
  @override
  $FutureProviderElement<List<Specialty>> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<Specialty>> create(Ref ref) {
    return specialties(ref);
  }
}

String _$specialtiesHash() => r'85437003dd39bec35582a40d85508126a75b72c7';

/// A specialty's procedures, each with its template's summary when it has one (for the version and draft badges).

@ProviderFor(specialtyProcedures)
final specialtyProceduresProvider = SpecialtyProceduresFamily._();

/// A specialty's procedures, each with its template's summary when it has one (for the version and draft badges).

final class SpecialtyProceduresProvider
    extends
        $FunctionalProvider<AsyncValue<List<(Procedure, TemplateSummary?)>>, List<(Procedure, TemplateSummary?)>, FutureOr<List<(Procedure, TemplateSummary?)>>>
    with $FutureModifier<List<(Procedure, TemplateSummary?)>>, $FutureProvider<List<(Procedure, TemplateSummary?)>> {
  /// A specialty's procedures, each with its template's summary when it has one (for the version and draft badges).
  SpecialtyProceduresProvider._({required SpecialtyProceduresFamily super.from, required String super.argument})
    : super(retry: _noRetry, name: r'specialtyProceduresProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$specialtyProceduresHash();

  @override
  String toString() {
    return r'specialtyProceduresProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<(Procedure, TemplateSummary?)>> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<(Procedure, TemplateSummary?)>> create(Ref ref) {
    final argument = this.argument as String;
    return specialtyProcedures(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is SpecialtyProceduresProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$specialtyProceduresHash() => r'8935b8e945b2f46ee9b0fd736c017f65aeb3ea55';

/// A specialty's procedures, each with its template's summary when it has one (for the version and draft badges).

final class SpecialtyProceduresFamily extends $Family with $FunctionalFamilyOverride<FutureOr<List<(Procedure, TemplateSummary?)>>, String> {
  SpecialtyProceduresFamily._()
    : super(retry: _noRetry, name: r'specialtyProceduresProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  /// A specialty's procedures, each with its template's summary when it has one (for the version and draft badges).

  SpecialtyProceduresProvider call(String specialtyId) => SpecialtyProceduresProvider._(argument: specialtyId, from: this);

  @override
  String toString() => r'specialtyProceduresProvider';
}

/// The forms not tied to a procedure: general forms (`kind=general`), then general anaesthesia (`kind=ga`).

@ProviderFor(generalTemplates)
final generalTemplatesProvider = GeneralTemplatesProvider._();

/// The forms not tied to a procedure: general forms (`kind=general`), then general anaesthesia (`kind=ga`).

final class GeneralTemplatesProvider extends $FunctionalProvider<AsyncValue<List<TemplateSummary>>, List<TemplateSummary>, FutureOr<List<TemplateSummary>>>
    with $FutureModifier<List<TemplateSummary>>, $FutureProvider<List<TemplateSummary>> {
  /// The forms not tied to a procedure: general forms (`kind=general`), then general anaesthesia (`kind=ga`).
  GeneralTemplatesProvider._()
    : super(
        from: null,
        argument: null,
        retry: _noRetry,
        name: r'generalTemplatesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$generalTemplatesHash();

  @$internal
  @override
  $FutureProviderElement<List<TemplateSummary>> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<TemplateSummary>> create(Ref ref) {
    return generalTemplates(ref);
  }
}

String _$generalTemplatesHash() => r'b586a12cb6d7737f3ea0030bf023fcd7cb689e2d';

@ProviderFor(templateDetail)
final templateDetailProvider = TemplateDetailFamily._();

final class TemplateDetailProvider extends $FunctionalProvider<AsyncValue<TemplateDetail>, TemplateDetail, FutureOr<TemplateDetail>>
    with $FutureModifier<TemplateDetail>, $FutureProvider<TemplateDetail> {
  TemplateDetailProvider._({required TemplateDetailFamily super.from, required String super.argument})
    : super(retry: _noRetry, name: r'templateDetailProvider', isAutoDispose: true, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$templateDetailHash();

  @override
  String toString() {
    return r'templateDetailProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<TemplateDetail> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<TemplateDetail> create(Ref ref) {
    final argument = this.argument as String;
    return templateDetail(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is TemplateDetailProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$templateDetailHash() => r'dc0858dc2c39f8b992d1a3373a468ef748e88d8d';

final class TemplateDetailFamily extends $Family with $FunctionalFamilyOverride<FutureOr<TemplateDetail>, String> {
  TemplateDetailFamily._() : super(retry: _noRetry, name: r'templateDetailProvider', dependencies: null, $allTransitiveDependencies: null, isAutoDispose: true);

  TemplateDetailProvider call(String id) => TemplateDetailProvider._(argument: id, from: this);

  @override
  String toString() => r'templateDetailProvider';
}
