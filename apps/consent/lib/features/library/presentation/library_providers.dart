import 'package:dl_core/api/api_config.dart';

import '../../clinics/presentation/clinic_providers.dart' show dcApiClientProvider;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/fake_library_repository.dart';
import '../data/http_library_repository.dart';
import '../domain/library_models.dart';

part 'library_providers.g.dart';

@Riverpod(keepAlive: true)
LibraryRepository libraryRepository(Ref ref) => ApiConfig.useRealApi ? HttpLibraryRepository(ref.watch(dcApiClientProvider)) : const FakeLibraryRepository();

Duration? _noRetry(int retryCount, Object error) => null;

@Riverpod(retry: _noRetry)
Future<List<Specialty>> specialties(Ref ref) => ref.watch(libraryRepositoryProvider).specialties();

/// A specialty's procedures, each with its template's summary when it has one (for the version and draft badges).
@Riverpod(retry: _noRetry)
Future<List<(Procedure, TemplateSummary?)>> specialtyProcedures(Ref ref, String specialtyId) async {
  final repo = ref.watch(libraryRepositoryProvider);
  final (procedures, templates) = await (repo.procedures(specialtyId), repo.templates(specialtyId: specialtyId)).wait;
  final byId = {for (final t in templates) t.id: t};
  return [for (final p in procedures) (p, byId[p.templateId])];
}

/// The forms not tied to a procedure: general forms (`kind=general`), then general anaesthesia (`kind=ga`).
@Riverpod(retry: _noRetry)
Future<List<TemplateSummary>> generalTemplates(Ref ref) async {
  final repo = ref.watch(libraryRepositoryProvider);
  final (general, ga) = await (repo.templates(kind: 'general'), repo.templates(kind: 'ga')).wait;
  return [...general, ...ga];
}

@Riverpod(retry: _noRetry)
Future<TemplateDetail> templateDetail(Ref ref, String id) => ref.watch(libraryRepositoryProvider).template(id);
