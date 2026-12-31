import '../../cases/domain/case_models.dart';
import 'consult_models.dart';

/// The answer text written so far, while the AI is still writing it (no sources yet).
typedef OnPartial = void Function(String text);

/// AI legal consultant (PROJECT1_PLAN.md §5.5–5.7). Answers cite regulation articles or refuse.
abstract interface class ConsultRepository {
  Future<List<String>> suggestedQuestions();
  Future<ConsultMessage> ask(String question, {required List<ConsultMessage> history, OnPartial? onPartial});
  Future<RegulationSource> getSource(Citation citation);

  /// The questions already asked about a case and their answers. [pendingAnswerId] is an answer still being
  /// written (the app was closed while waiting); [awaitAnswer] picks it up.
  Future<({List<ConsultMessage> messages, String? pendingAnswerId})> caseThread(String caseId);

  /// A follow-up question about a case, answered with its analysis and sources. Throws `analysis_required`
  /// before the case has an analysis.
  Future<ConsultMessage> askAboutCase(String caseId, String question, {OnPartial? onPartial});

  Future<ConsultMessage> awaitAnswer(String answerId, {OnPartial? onPartial});
}
