import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../domain/case_models.dart';
import 'cases_providers.dart';

part 'case_actions.g.dart';

/// Commands on a case. Kept out of widgets so screens only render state and call these.
/// Kept alive: screens only `read` it, so an auto-disposed instance was gone by the time a request returned, and the
/// refresh after it threw "Cannot use the Ref … after it has been disposed" (the request itself had gone through).
@Riverpod(keepAlive: true)
class CaseActions extends _$CaseActions {
  @override
  void build() {}

  Future<void> submitForReview(String caseId) async {
    await ref.read(casesRepositoryProvider).submitForReview(caseId);
    invalidateCases(ref, caseId);
  }

  /// Starts the analysis of a draft (saved, but its analysis never started) or re-runs a failed one.
  Future<void> startAnalysis(String caseId) async {
    await ref.read(casesRepositoryProvider).startAnalysis(caseId);
    ref.invalidate(casePipelineProvider(caseId));
    invalidateCases(ref, caseId);
  }

  Future<void> analysisFinished(String caseId) async => invalidateCases(ref, caseId);

  /// Fills the draft's «(…)» gaps; empty values are skipped.
  Future<void> fillGaps(String caseId, Map<DraftGap, String> values) async {
    await ref.read(casesRepositoryProvider).fillGaps(caseId, values);
    ref.invalidate(caseDraftProvider(caseId));
  }

  /// Records (or clears, with null) the case's final outcome; every stage shows it.
  Future<void> recordOutcome(DentalCase c, CaseOutcome? outcome, {String note = ''}) async {
    await ref.read(casesRepositoryProvider).recordOutcome(c.id, outcome, note: note);
    ref.invalidate(casesListProvider);
    for (final s in c.stages) {
      ref.invalidate(caseDetailProvider(s.id));
    }
    ref.invalidate(caseDetailProvider(c.id));
  }

  Future<void> rate(RatingTarget target, String targetId, {required bool useful, String? comment}) =>
      ref.read(casesRepositoryProvider).rate(target: target, targetId: targetId, useful: useful, comment: comment);
}
