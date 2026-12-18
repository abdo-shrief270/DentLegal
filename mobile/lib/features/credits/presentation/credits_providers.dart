import 'package:dl_core/api/api_config.dart';
import 'package:dl_core/api/api_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/fake_credits_repository.dart';
import '../data/http_credits_repository.dart';
import '../domain/credit_models.dart';
import '../domain/credits_repository.dart';

part 'credits_providers.g.dart';

@Riverpod(keepAlive: true)
CreditsRepository creditsRepository(Ref ref) => ApiConfig.useRealApi ? HttpCreditsRepository(ref.watch(apiClientProvider)) : FakeCreditsRepository();

/// Not kept alive: re-read whenever a screen showing it opens, so it reflects requests made since.
@riverpod
Future<CreditBalance> creditBalance(Ref ref) => ref.watch(creditsRepositoryProvider).balance();

/// The history, newest first, one page at a time.
@riverpod
class CreditHistory extends _$CreditHistory {
  String? _cursor;

  @override
  Future<List<CreditLine>> build() async {
    final page = await ref.watch(creditsRepositoryProvider).history();
    _cursor = page.nextCursor;
    return page.lines;
  }

  bool get hasMore => _cursor != null;

  Future<void> loadMore() async {
    final current = state.value;
    if (_cursor == null || current == null || state.isLoading) return;
    final page = await ref.read(creditsRepositoryProvider).history(cursor: _cursor);
    _cursor = page.nextCursor;
    if (ref.mounted) state = AsyncData([...current, ...page.lines]);
  }
}
