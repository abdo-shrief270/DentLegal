import 'dart:async';

import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';

import '../../cases/data/api_mappers.dart';
import '../../cases/data/http_cases_repository.dart';
import '../../cases/domain/case_models.dart';
import '../domain/consult_models.dart';
import '../domain/consult_repository.dart';

/// «المستشار القانوني الذكي» against the Laravel API (S2.6). Asking returns at once with a pending answer that is
/// polled every 0.4 s until it is answered, refused or failed (usually 5–10 s); while pending, the text written so far
/// comes back as `partial_text`. The server keeps the thread and its history.
class HttpConsultRepository implements ConsultRepository {
  HttpConsultRepository(
    this._api, {
    this.pollEvery = const Duration(milliseconds: 400),
    this.retryAfter = const Duration(seconds: 1),
    this.giveUpAfter = const Duration(seconds: 120),
  });

  final ApiClient _api;
  final Duration pollEvery;

  /// Wait after a network error before polling again.
  final Duration retryAfter;
  final Duration giveUpAfter;
  String? _consultationId;

  @override
  Future<List<String>> suggestedQuestions() async => (await _api.get<List<dynamic>>('/consultations/suggested-questions')).cast<String>();

  /// A [history] without an earlier answer starts a new thread (the chat passes the question just typed);
  /// otherwise the question follows up in the current one.
  @override
  Future<ConsultMessage> ask(String question, {required List<ConsultMessage> history, OnPartial? onPartial}) async {
    if (!history.any((m) => !m.fromDentist)) _consultationId = null;
    final pending = _consultationId == null
        ? await _api.post<Json>('/consultations', body: {'question': question})
        : await _api.post<Json>('/consultations/$_consultationId/messages', body: {'question': question});
    _consultationId = pending['consultation_id'] as String?;
    return awaitAnswer(pending['id'] as String, onPartial: onPartial);
  }

  @override
  Future<({List<ConsultMessage> messages, String? pendingAnswerId})> caseThread(String caseId) async {
    final thread = await _api.get<Json>('/cases/$caseId/questions');
    final rows = (thread['messages'] as List? ?? const []).cast<Json>();
    final messages = <ConsultMessage>[];
    String? pending;
    for (final m in rows) {
      if (m['role'] == 'user') {
        messages.add(ConsultMessage(id: m['id'] as String, fromDentist: true, text: m['text'] as String? ?? ''));
      } else if (m['status'] == 'pending') {
        pending = m['id'] as String;
      } else if (m['status'] == 'answered' || m['status'] == 'refused') {
        messages.add(message(m));
      }
      // A failed answer leaves the question without a reply; the dentist can ask again.
    }
    return (messages: messages, pendingAnswerId: pending);
  }

  @override
  Future<ConsultMessage> askAboutCase(String caseId, String question, {OnPartial? onPartial}) async {
    final pending = await _api.post<Json>('/cases/$caseId/questions', body: {'question': question});
    return awaitAnswer(pending['id'] as String, onPartial: onPartial);
  }

  @override
  Future<RegulationSource> getSource(Citation citation) => HttpCasesRepository.fetchRegulationSource(_api, citation);

  @override
  Future<ConsultMessage> awaitAnswer(String messageId, {OnPartial? onPartial}) async {
    final deadline = DateTime.now().add(giveUpAfter);
    String? shown;
    while (true) {
      final Json m;
      try {
        m = await _api.get<Json>('/consultation-messages/$messageId');
      } on ApiError catch (e) {
        if ((e.code == 'network_error' || e.code == 'timeout') && DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(retryAfter);
          continue;
        }
        rethrow;
      }
      switch (m['status']) {
        case 'answered' || 'refused':
          return message(m);
        case 'pending':
          final partial = m['partial_text'] as String?;
          if (onPartial != null && partial != null && partial.isNotEmpty && partial != shown) onPartial(shown = partial);
        case 'failed':
          throw ApiError(m['error'] as String? ?? 'ai_unavailable', 'تعذّر الحصول على إجابة الآن. حاول مرة أخرى بعد قليل.');
      }
      if (DateTime.now().isAfter(deadline)) throw ApiError.timeout;
      await Future<void>.delayed(pollEvery);
    }
  }

  /// An answer row → one chat bubble: paragraphs joined, each verified source cited once.
  static ConsultMessage message(Json m) {
    final answer = (m['answer'] as Json?) ?? const {};
    final paragraphs = (answer['paragraphs'] as List?)?.cast<Json>() ?? const <Json>[];
    final seen = <String>{};
    final citations = [
      for (final p in paragraphs)
        for (final c in ApiMappers.citations(p['citations']))
          if (c.verified && !c.isDocument && seen.add(c.ref)) c,
    ];
    return ConsultMessage(
      id: m['id'] as String,
      fromDentist: false,
      text: paragraphs.map((p) => p['text'] as String? ?? '').where((t) => t.isNotEmpty).join('\n\n'),
      citations: citations,
      refused: m['status'] == 'refused',
    );
  }
}
