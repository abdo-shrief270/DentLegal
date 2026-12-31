import 'package:dl_core/api/api_config.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/api/api_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../cases/domain/case_models.dart';
import '../../cases/presentation/cases_providers.dart';
import '../data/fake_consult_repository.dart';
import '../data/http_consult_repository.dart';
import '../domain/consult_models.dart';
import '../domain/consult_repository.dart';

part 'consult_controller.g.dart';

@Riverpod(keepAlive: true)
ConsultRepository consultRepository(Ref ref) => ApiConfig.useRealApi ? HttpConsultRepository(ref.watch(apiClientProvider)) : FakeConsultRepository();

@riverpod
Future<List<String>> suggestedQuestions(Ref ref) => ref.watch(consultRepositoryProvider).suggestedQuestions();

class ConsultState {
  const ConsultState({this.messages = const [], this.waiting = false, this.partial, this.error, this.loading = false});
  final List<ConsultMessage> messages;
  final bool waiting;

  /// The answer as it is being written, shown until the full answer with its sources arrives.
  final String? partial;
  final String? error;

  /// The earlier questions are being loaded (case threads).
  final bool loading;

  static const _keep = Object();

  /// [error] is cleared unless given; [partial] is kept unless given (pass null to clear it).
  ConsultState copyWith({List<ConsultMessage>? messages, bool? waiting, Object? partial = _keep, String? error, bool? loading}) => ConsultState(
    messages: messages ?? this.messages,
    waiting: waiting ?? this.waiting,
    partial: identical(partial, _keep) ? this.partial : partial as String?,
    error: error,
    loading: loading ?? this.loading,
  );
}

/// Waits for one answer: shows its text as it is written, then the answer itself, or the error.
Future<void> _answer(
  Future<ConsultMessage> Function(OnPartial onPartial) call, {
  required ConsultState Function() get,
  required void Function(ConsultState) set,
  required bool Function() mounted,
}) async {
  set(get().copyWith(waiting: true, partial: null));
  try {
    final answer = await call((text) {
      if (mounted()) set(get().copyWith(partial: text));
    });
    if (mounted()) set(get().copyWith(messages: [...get().messages, answer], waiting: false, partial: null));
  } on Object catch (e) {
    if (mounted()) set(get().copyWith(waiting: false, partial: null, error: e is ApiError ? e.message : 'تعذّر الحصول على إجابة. حاول مرة أخرى.'));
  }
}

@Riverpod(keepAlive: true)
class ConsultController extends _$ConsultController {
  int _id = 0;

  @override
  ConsultState build() => const ConsultState();

  Future<void> ask(String question) async {
    final text = question.trim();
    if (text.isEmpty || state.waiting) return;
    final mine = ConsultMessage(id: 'q${_id++}', fromDentist: true, text: text);
    state = state.copyWith(messages: [...state.messages, mine]);
    final history = state.messages;
    await _answer(
      (onPartial) => ref.read(consultRepositoryProvider).ask(text, history: history, onPartial: onPartial),
      get: () => state,
      set: (s) => state = s,
      mounted: () => ref.mounted,
    );
  }

  Future<void> rate(String messageId, {required bool useful, String? comment}) async {
    state = state.copyWith(messages: [for (final m in state.messages) m.id == messageId ? m.copyWith(ratedUseful: useful) : m]);
    await ref.read(casesRepositoryProvider).rate(target: RatingTarget.consultAnswer, targetId: messageId, useful: useful, comment: comment);
  }
}

/// «اسأل عن قضيتك»: follow-up questions about one case, answered with its analysis. One thread per case, kept by the
/// server; an answer still being written when the screen was closed is picked up again.
@riverpod
class CaseQuestionsController extends _$CaseQuestionsController {
  int _id = 0;

  @override
  ConsultState build(String caseId) {
    Future.microtask(_load);
    return const ConsultState(loading: true);
  }

  ConsultRepository get _repo => ref.read(consultRepositoryProvider);

  Future<void> _load() async {
    try {
      final thread = await _repo.caseThread(caseId);
      if (!ref.mounted) return;
      state = state.copyWith(messages: thread.messages, loading: false);
      final pending = thread.pendingAnswerId;
      if (pending != null) {
        await _answer(
          (onPartial) => _repo.awaitAnswer(pending, onPartial: onPartial),
          get: () => state,
          set: (s) => state = s,
          mounted: () => ref.mounted,
        );
      }
    } on Object catch (e) {
      if (ref.mounted) state = state.copyWith(loading: false, error: e is ApiError ? e.message : 'تعذّر تحميل الأسئلة السابقة.');
    }
  }

  Future<void> ask(String question) async {
    final text = question.trim();
    if (text.isEmpty || state.waiting || state.loading) return;
    state = state.copyWith(
      messages: [
        ...state.messages,
        ConsultMessage(id: 'local-q${_id++}', fromDentist: true, text: text),
      ],
    );
    await _answer(
      (onPartial) => _repo.askAboutCase(caseId, text, onPartial: onPartial),
      get: () => state,
      set: (s) => state = s,
      mounted: () => ref.mounted,
    );
  }

  Future<void> rate(String messageId, {required bool useful, String? comment}) async {
    state = state.copyWith(messages: [for (final m in state.messages) m.id == messageId ? m.copyWith(ratedUseful: useful) : m]);
    await ref.read(casesRepositoryProvider).rate(target: RatingTarget.consultAnswer, targetId: messageId, useful: useful, comment: comment);
  }
}
