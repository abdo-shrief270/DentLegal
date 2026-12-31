import 'package:dl_core/api/api_config.dart';
import 'package:dl_core/api/api_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/fake_nda_repository.dart';
import '../data/http_nda_repository.dart';
import '../domain/nda_models.dart';
import '../domain/nda_repository.dart';

part 'nda_providers.g.dart';

@Riverpod(keepAlive: true)
NdaRepository ndaRepository(Ref ref) => ApiConfig.useRealApi ? HttpNdaRepository(ref.watch(apiClientProvider)) : FakeNdaRepository();

/// Not kept alive: re-read whenever a screen showing it opens.
@riverpod
Future<NdaStatus> ndaStatus(Ref ref) => ref.watch(ndaRepositoryProvider).status();
