import 'dart:typed_data';

import 'package:freezed_annotation/freezed_annotation.dart';

part 'case_models.freezed.dart';

/// Platform status of a case (PROJECT1_PLAN.md §1.1), per stage.
enum CaseStatus { draft, analyzing, aiReady, lawyerReview, approved, failed }

enum CaseType { complaint, officialNotice, shariaBoard, preventive }

enum ClaimType { compensation, disciplinary, unknown }

enum RiskLevel { low, medium, high }

/// The client's eight response types, one per procedural stage. Only those with an approved template can be added.
enum CaseStage { statement, investigation, settlement, defenseMemo, appeal, disciplinary, grievance, insuranceClaim }

/// How the case ended (the client's nine final outcomes).
enum CaseOutcome { dismissed, settled, liabilityFound, noLiability, appealed, professionalViolation, grievance, insuranceClaim, insuranceDispute }

/// One stage of a case as the case screen lists it. Each stage is its own case on the server, with its own documents,
/// analysis, draft and review.
@freezed
abstract class StageSummary with _$StageSummary {
  const factory StageSummary({
    required String id,
    required int no,
    required String code,
    CaseStage? stage,
    required CaseStatus status,
    required DateTime receivedOn,
    DateTime? approvedAt,
  }) = _StageSummary;
}

@freezed
abstract class OutcomeRecord with _$OutcomeRecord {
  const factory OutcomeRecord({required CaseOutcome outcome, String? note, DateTime? recordedAt}) = _OutcomeRecord;
}

enum DocumentKind { complaintLetter, medicalRecord, consentForm, radiology, referral, insurance, other }

@freezed
abstract class CaseDocument with _$CaseDocument {
  const factory CaseDocument({
    required String id,
    required String ref,
    required String name,
    required DocumentKind kind,
    required int pages,
    required String sizeLabel,
    @Default(false) bool isImage,
    @Default(false) bool lowQuality,

    /// The picked file's bytes, held until it is uploaded (real API mode). Bytes, not a path: a browser gives none.
    Uint8List? bytes,
    String? mime,
  }) = _CaseDocument;
}

@freezed
abstract class DentalCase with _$DentalCase {
  const factory DentalCase({
    required String id,
    required String code,
    required String title,
    required CaseType caseType,
    required ClaimType claimType,
    required String authority,
    required String complaintNo,
    required DateTime receivedOn,
    required String procedure,
    required DateTime procedureDate,
    required String patientCode,
    required String facts,
    required CaseStatus status,
    required DateTime createdAt,
    required DateTime updatedAt,
    @Default([]) List<CaseDocument> documents,
    RiskLevel? risk,
    int? positionStrength,
    String? lawyerName,
    DateTime? submittedAt,
    DateTime? approvedAt,

    /// Set on a later stage: the first stage's id. Null on the first stage.
    String? rootCaseId,
    CaseStage? stage,

    /// The whole case, first stage first (one entry when it has a single stage).
    @Default([]) List<StageSummary> stages,
    OutcomeRecord? outcome,
    @Default(false) bool canAddStage,
    @Default(<CaseStage>{}) Set<CaseStage> availableStages,
    @Default(false) bool canRecordOutcome,
  }) = _DentalCase;

  const DentalCase._();

  /// The stage this case is at now: the latest one.
  StageSummary? get latestStage => stages.isEmpty ? null : stages.last;

  /// The status the case card shows: the latest stage's.
  CaseStatus get currentStatus => latestStage?.status ?? status;

  int get stageNo => stages.where((s) => s.id == id).firstOrNull?.no ?? 1;
}

/// A regulation excerpt retrieved by the engine (shown in the «نص المادة» sheet).
@freezed
abstract class RegulationSource with _$RegulationSource {
  const factory RegulationSource({
    required String ref,
    required String law,
    required String label,
    required String title,
    required String text,
    required double score,
  }) = _RegulationSource;
}

/// Citation inside an answer, analysis point or draft paragraph: a regulation (S…) or a case document (D…).
@freezed
abstract class Citation with _$Citation {
  /// [chunkId] identifies the regulation text behind an S ref (`GET /knowledge/chunks/{id}`); null for document refs.
  const factory Citation({required String ref, required String label, @Default(true) bool verified, int? chunkId}) = _Citation;

  const Citation._();

  bool get isDocument => ref.startsWith('D');
}

enum Urgency { urgent, beforeHearing, normal }

@freezed
abstract class AnalysisPoint with _$AnalysisPoint {
  const factory AnalysisPoint({required String text, @Default([]) List<Citation> citations, RiskLevel? severity, Urgency? urgency}) = _AnalysisPoint;
}

@freezed
abstract class CaseAnalysis with _$CaseAnalysis {
  const factory CaseAnalysis({
    required String caseId,

    /// The analysis id (what a rating points at).
    @Default('') String id,
    required int positionStrength,
    required RiskLevel risk,
    required String summary,
    required List<AnalysisPoint> strengths,
    required List<AnalysisPoint> weaknesses,
    required List<AnalysisPoint> actions,
    required List<RegulationSource> sources,
    @Default(true) bool sourcesSufficient,
  }) = _CaseAnalysis;
}

@freezed
abstract class DraftParagraph with _$DraftParagraph {
  const factory DraftParagraph({required String text, @Default(false) bool legalClaim, @Default([]) List<Citation> citations}) = _DraftParagraph;

  const DraftParagraph._();

  /// A legal claim without a verified regulation citation is shown as «غير مسند».
  bool get unsupported => legalClaim && !citations.any((c) => !c.isDocument && c.verified);
}

@freezed
abstract class DraftSection with _$DraftSection {
  const factory DraftSection({required String heading, required List<DraftParagraph> paragraphs}) = _DraftSection;
}

@freezed
abstract class CaseDraft with _$CaseDraft {
  const factory CaseDraft({
    required String caseId,

    /// The version id (what a rating points at).
    @Default('') String versionId,
    required int versionNo,
    required bool byLawyer,
    required String title,
    required String addressee,
    required String salutation,
    required DraftParagraph intro,
    required List<DraftSection> sections,
    required String closing,
    required List<String> attachments,
    String? approvedBy,
    DateTime? approvedAt,

    /// The «(…)» details the template needs and the file did not give; the dentist fills them before review.
    @Default([]) List<DraftGap> gaps,
    @Default(false) bool canFillGaps,
  }) = _CaseDraft;
}

/// A «(…)» gap: the field it is in, its position there, and the text around it.
@freezed
abstract class DraftGap with _$DraftGap {
  const factory DraftGap({required String field, required int index, required String before, required String after}) = _DraftGap;

  const DraftGap._();

  String get key => '$field#$index';
}

/// What the dentist enters in «إضافة مرحلة».
@freezed
abstract class NewStageInput with _$NewStageInput {
  const factory NewStageInput({required CaseStage stage, required DateTime receivedOn, @Default('') String referenceNo, @Default('') String notes}) =
      _NewStageInput;
}

enum PipelineStep { ocr, masking, retrieval, analysis, drafting, verification }

enum PipelineStepState { pending, running, done }

@freezed
abstract class PipelineProgress with _$PipelineProgress {
  const factory PipelineProgress({required Map<PipelineStep, PipelineStepState> steps, @Default(false) bool finished, String? error}) = _PipelineProgress;

  const PipelineProgress._();

  double get fraction => steps.values.where((s) => s == PipelineStepState.done).length / steps.length;
}

/// What the dentist enters in the four-step wizard.
@freezed
abstract class NewCaseInput with _$NewCaseInput {
  const factory NewCaseInput({
    required CaseType caseType,
    required String authority,
    required String complaintNo,
    required DateTime receivedOn,
    required String title,
    required String procedure,
    required DateTime procedureDate,
    required String patientCode,
    required ClaimType claimType,
    required String facts,
  }) = _NewCaseInput;
}

enum RatingTarget { consultAnswer, analysis, draft }

/// A case document's original bytes, held in memory only for the viewer (S3.12).
class DocumentFile {
  const DocumentFile({required this.bytes, required this.mime, required this.name});

  final Uint8List bytes;
  final String mime;
  final String name;

  bool get isPdf => mime == 'application/pdf';
  bool get isImage => mime.startsWith('image/');
}
