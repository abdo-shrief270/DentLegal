import 'case_models.dart';

/// Cases, documents, analysis and drafts (PROJECT1_PLAN.md §4.2, dentist endpoints).
/// Implemented by the fake repository now and by the Laravel API client later.
abstract interface class CasesRepository {
  Future<List<DentalCase>> listCases();
  Future<DentalCase> getCase(String id);

  /// Creates the case without its files; [uploadDocument] sends them one by one, so a dropped connection only
  /// repeats the file that failed.
  Future<DentalCase> createCase(NewCaseInput input);

  /// Uploads one picked file to the case. Network errors and timeouts are retried a few times before giving up.
  Future<CaseDocument> uploadDocument(String caseId, CaseDocument doc);

  /// Starts OCR → masking → retrieval → analysis → draft → verification.
  Future<void> startAnalysis(String caseId);

  /// Live pipeline status (the app polls `/cases/{id}/analysis/status` every 3 s).
  Stream<PipelineProgress> watchPipeline(String caseId);

  Future<CaseAnalysis> getAnalysis(String caseId);
  Future<CaseDraft> getDraft(String caseId);
  Future<void> submitForReview(String caseId);

  /// Fills the draft's «(…)» gaps (`POST /cases/{id}/draft/gaps`), keyed by [DraftGap.key]; returns the new draft.
  Future<CaseDraft> fillGaps(String caseId, Map<DraftGap, String> values);

  /// «إضافة مرحلة» (`POST /cases/{id}/stages`): the next stage, as a new draft case to add documents to and analyse.
  Future<DentalCase> addStage(String caseId, NewStageInput input);

  /// «النتيجة النهائية» (`PUT /cases/{id}/outcome`); null clears it.
  Future<DentalCase> recordOutcome(String caseId, CaseOutcome? outcome, {String note = ''});

  /// Regulation text behind a citation (`GET /knowledge/chunks/{id}`), for the «نص المادة» sheet.
  Future<RegulationSource> getSource(Citation citation);

  /// The original file through a 5-minute signed link (`GET /documents/{id}/view-url`), into memory, never to disk.
  Future<DocumentFile> openDocument(String documentId);

  Future<void> rate({required RatingTarget target, required String targetId, required bool useful, String? comment});
}
