import 'dart:typed_data';
import 'dart:convert';
import 'dart:async';

import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/fake/fake_latency.dart';

import '../../auth/domain/auth_models.dart';
import '../domain/case_models.dart';
import '../domain/case_stages.dart';
import '../domain/cases_repository.dart';
import 'fake_data.dart';

/// In-memory cases with a simulated analysis pipeline. Changes last until the app restarts.
class FakeCasesRepository implements CasesRepository {
  FakeCasesRepository({required DentistProfile? Function() currentProfile, DateTime Function()? clock})
    : _currentProfile = currentProfile, // ignore: prefer_initializing_formals
      _clock = clock ?? DateTime.now {
    _cases.addAll(seedCases(_clock()));
  }

  final DentistProfile? Function() _currentProfile;
  final DateTime Function() _clock;
  final List<DentalCase> _cases = [];
  final Map<String, StreamController<PipelineProgress>> _pipelines = {};
  final Map<String, PipelineProgress> _progress = {};
  int _next = 160;

  /// How long each pipeline step takes in the demo (the real target is under 10 minutes in total).
  Duration stepDuration = const Duration(milliseconds: 1100);

  DentalCase _find(String id) => _cases.firstWhere((c) => c.id == id, orElse: () => throw StateError('case not found: $id'));

  /// Fake gap values typed by the dentist, per case.
  final Map<String, String> _gapFills = {};

  static const _gapField = 'sections.0.paragraphs.0';

  /// The stages, outcome and actions the API adds to a case.
  DentalCase _decorate(DentalCase c) {
    final rootId = c.rootCaseId ?? c.id;
    final chain = [_find(rootId), ..._cases.where((x) => x.rootCaseId == rootId)];
    final root = chain.first;
    final latest = chain.last;
    CaseStage? kind(DentalCase s) => s.stage ?? (s.caseType == CaseType.complaint || s.caseType == CaseType.officialNotice ? CaseStage.reportStatement : null);
    final latestKind = kind(latest);
    final guidance = c.stage?.guidanceOnly ?? false;
    return c.copyWith(
      stage: kind(c),
      stages: [
        for (final (i, s) in chain.indexed)
          StageSummary(id: s.id, no: i + 1, code: s.code, stage: kind(s), status: s.status, receivedOn: s.receivedOn, approvedAt: s.approvedAt),
      ],
      outcome: root.outcome,
      canAddStage: root.outcome == null && (latest.status == CaseStatus.approved || latest.stage == CaseStage.settlement) && chain.length < 10,
      canRecordOutcome: chain.any((s) => s.status == CaseStatus.approved || s.stage == CaseStage.settlement),
      requirements: kind(c)?.requirements ?? const [],
      nextStages: latestKind?.usualNext ?? const [],
      outcomeOptions: {...?latestKind?.group.outcomes, ...CaseOutcome.values}.toList(),
      canUploadDocuments: c.status == CaseStatus.draft && !guidance,
    );
  }

  void _replace(DentalCase updated) => _cases[_cases.indexWhere((c) => c.id == updated.id)] = updated;

  @override
  Future<List<DentalCase>> listCases() async {
    await fakeLatency();
    return [for (final c in _cases.where((c) => c.rootCaseId == null)) _decorate(c)]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  @override
  Future<DentalCase> getCase(String id) async {
    await fakeLatency(250);
    return _decorate(_find(id));
  }

  @override
  Future<DentalCase> createCase(NewCaseInput input) async {
    await fakeLatency(700);
    final now = _clock();
    final created = DentalCase(
      id: 'c-${_next++}',
      code: 'DL-${now.year}-0${_next - 1}',
      title: input.title,
      caseType: input.caseType,
      stage: input.stage,
      stageData: input.stageData,
      claimType: input.claimType,
      authority: input.authority,
      complaintNo: input.complaintNo,
      receivedOn: input.receivedOn,
      procedure: input.procedure,
      procedureDate: input.procedureDate,
      patientCode: input.patientCode,
      facts: input.facts,
      status: CaseStatus.draft,
      createdAt: now,
      updatedAt: now,
    );
    _cases.add(created);
    return _decorate(created);
  }

  @override
  Future<CaseDocument> uploadDocument(String caseId, CaseDocument doc) async {
    await fakeLatency(400);
    final uploaded = doc.copyWith(bytes: null);
    final c = _find(caseId);
    _replace(c.copyWith(documents: [...c.documents, uploaded]));
    return uploaded;
  }

  @override
  Future<void> startAnalysis(String caseId) async {
    await fakeLatency(300);
    if (_find(caseId).stage == CaseStage.settlement) throw const ApiError('stage_guidance_only', 'مرحلة الصلح توجيهات فقط، بلا تحليل ولا رد.', status: 422);
    _replace(_find(caseId).copyWith(status: CaseStatus.analyzing, updatedAt: _clock()));
    _progress[caseId] = PipelineProgress(steps: {for (final s in PipelineStep.values) s: PipelineStepState.pending});
    unawaited(_run(caseId));
  }

  Future<void> _run(String caseId) async {
    for (final step in PipelineStep.values) {
      _emit(caseId, _progress[caseId]!.copyWith(steps: {..._progress[caseId]!.steps, step: PipelineStepState.running}));
      await Future<void>.delayed(stepDuration);
      _emit(caseId, _progress[caseId]!.copyWith(steps: {..._progress[caseId]!.steps, step: PipelineStepState.done}));
    }
    _replace(_find(caseId).copyWith(status: CaseStatus.aiReady, risk: RiskLevel.medium, positionStrength: 68, updatedAt: _clock()));
    _emit(caseId, _progress[caseId]!.copyWith(finished: true));
  }

  void _emit(String caseId, PipelineProgress progress) {
    _progress[caseId] = progress;
    _pipelines[caseId]?.add(progress);
  }

  @override
  Stream<PipelineProgress> watchPipeline(String caseId) {
    final controller = _pipelines.putIfAbsent(caseId, StreamController<PipelineProgress>.broadcast);
    final current = _progress[caseId] ?? PipelineProgress(steps: {for (final s in PipelineStep.values) s: PipelineStepState.done}, finished: true);
    return Stream<PipelineProgress>.value(current).asyncExpand((first) async* {
      yield first;
      if (!first.finished) yield* controller.stream;
    });
  }

  @override
  Future<CaseAnalysis> getAnalysis(String caseId) async {
    await fakeLatency();
    return analysisFor(_find(caseId));
  }

  @override
  Future<CaseDraft> getDraft(String caseId) async {
    await fakeLatency();
    final profile = _currentProfile();
    final c = _find(caseId);
    final draft = draftFor(c, dentistName: profile?.name ?? 'الممارس الصحي', licenseNo: profile?.licenseNo);
    if (c.status == CaseStatus.approved) return draft;
    // The demo draft leaves one detail for the dentist: the date of the first visit.
    final filled = _gapFills[caseId];
    final first = draft.sections.first.paragraphs.first;
    final text = first.text.replaceFirst('راجع المريض العيادة', 'راجع المريض العيادة بتاريخ ${filled ?? '(…)'}');
    return draft.copyWith(
      sections: [
        draft.sections.first.copyWith(
          paragraphs: [
            first.copyWith(text: text),
            ...draft.sections.first.paragraphs.skip(1),
          ],
        ),
        ...draft.sections.skip(1),
      ],
      gaps: filled == null
          ? const [DraftGap(field: _gapField, index: 0, before: 'راجع المريض العيادة بتاريخ', after: 'لتقييم الحالة، وأُجريت له أشعة…')]
          : const [],
      canFillGaps: c.status == CaseStatus.aiReady,
    );
  }

  @override
  Future<CaseDraft> fillGaps(String caseId, Map<DraftGap, String> values) async {
    await fakeLatency(400);
    final value = values.entries.where((e) => e.key.field == _gapField && e.key.index == 0).firstOrNull?.value.trim() ?? '';
    if (value.isNotEmpty) _gapFills[caseId] = value;
    return getDraft(caseId);
  }

  @override
  Future<DentalCase> addStage(String caseId, NewStageInput input) async {
    await fakeLatency(500);
    final rootId = _find(caseId).rootCaseId ?? caseId;
    final root = _find(rootId);
    final decorated = _decorate(root);
    if (!decorated.canAddStage) throw const ApiError('invalid_state', 'أكمل المرحلة الحالية حتى يعتمدها المحامي قبل إضافة مرحلة جديدة.', status: 409);
    final now = _clock();
    final stage = root.copyWith(
      id: 'c-${_next++}',
      code: '${root.code}-${decorated.stages.length + 1}',
      rootCaseId: rootId,
      stage: input.stage,
      stageData: input.stageData,
      receivedOn: input.receivedOn ?? now,
      authority: input.authority.trim().isEmpty ? root.authority : input.authority.trim(),
      complaintNo: input.referenceNo.trim().isEmpty ? root.complaintNo : input.referenceNo.trim(),
      facts: input.notes.trim(),
      status: CaseStatus.draft,
      documents: const [],
      risk: null,
      positionStrength: null,
      lawyerName: null,
      submittedAt: null,
      approvedAt: null,
      createdAt: now,
      updatedAt: now,
    );
    _cases.add(stage);
    _replace(root.copyWith(updatedAt: now));
    return _decorate(stage);
  }

  @override
  Future<DentalCase> recordOutcome(String caseId, CaseOutcome? outcome, {String note = ''}) async {
    await fakeLatency(400);
    final root = _find(_find(caseId).rootCaseId ?? caseId);
    _replace(
      root.copyWith(
        outcome: outcome == null ? null : OutcomeRecord(outcome: outcome, note: note.trim().isEmpty ? null : note.trim(), recordedAt: _clock()),
      ),
    );
    return _decorate(_find(caseId));
  }

  @override
  Future<void> submitForReview(String caseId) async {
    await fakeLatency(600);
    final now = _clock();
    _replace(_find(caseId).copyWith(status: CaseStatus.lawyerReview, submittedAt: now, updatedAt: now));
  }

  @override
  Future<RegulationSource> getSource(Citation citation) async {
    await fakeLatency(150);
    return sourceByRef(citation.ref);
  }

  @override
  Future<void> rate({required RatingTarget target, required String targetId, required bool useful, String? comment}) => fakeLatency(250);

  /// Fake mode has no stored files: a text page stands in for the original.
  @override
  Future<DocumentFile> openDocument(String documentId) async {
    await fakeLatency(400);
    final text = 'معاينة تجريبية للمستند\n\nفي الوضع الحقيقي يُعرض الملف الأصلي (PDF أو صورة) من الخادم عبر رابط مؤقت، في الذاكرة فقط، مع منع لقطات الشاشة.';
    return DocumentFile(bytes: Uint8List.fromList(utf8.encode(text)), mime: 'text/plain', name: 'معاينة');
  }
}
