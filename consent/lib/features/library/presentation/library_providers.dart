import 'package:dl_core/api/api_config.dart';
import 'package:dl_core/api/api_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/fake_library_repository.dart';
import '../data/http_library_repository.dart';
import '../domain/library_models.dart';

part 'library_providers.g.dart';

@Riverpod(keepAlive: true)
LibraryRepository libraryRepository(Ref ref) => ApiConfig.useRealApi ? HttpLibraryRepository(ref.watch(apiClientProvider)) : const FakeLibraryRepository();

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

/// The general forms (`kind=general`), not tied to a specialty.
@Riverpod(retry: _noRetry)
Future<List<TemplateSummary>> generalTemplates(Ref ref) => ref.watch(libraryRepositoryProvider).templates(kind: 'general');

@Riverpod(retry: _noRetry)
Future<TemplateDetail> templateDetail(Ref ref, String id) => ref.watch(libraryRepositoryProvider).template(id);
