import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../domain/case_models.dart';
import '../domain/cases_repository.dart';
import 'api_mappers.dart';

/// Cases, documents, analysis and drafts against the Laravel API (PROJECT1_PLAN.md §4.2, dentist endpoints).
class HttpCasesRepository implements CasesRepository {
  HttpCasesRepository(this._api, {this.pollEvery = const Duration(seconds: 3), this.uploadAttempts = 3, this.uploadBackoff = const Duration(seconds: 2)});

  final ApiClient _api;
  final Duration pollEvery;

  /// Tries per file on a weak network, waiting [uploadBackoff] × the attempt number in between.
  final int uploadAttempts;
  final Duration uploadBackoff;

  @override
  Future<List<DentalCase>> listCases() async {
    final rows = await _api.get<List<dynamic>>('/cases', query: {'per_page': 50});
    return [for (final c in rows.cast<Json>()) ApiMappers.dentalCase(c)];
  }

  @override
  Future<DentalCase> getCase(String id) async => ApiMappers.dentalCase(await _api.get<Json>('/cases/$id'));

  /// Creates the case (facts are pattern-masked by the API before storage), then uploads each picked file
  /// (encrypted at rest by the API). A failed upload leaves the case as a draft the dentist can finish later.
  @override
  Future<DentalCase> createCase(NewCaseInput input) async {
    String day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final created = await _api.post<Json>(
      '/cases',
      body: {
        'case_type': ApiMappers.wire(input.caseType),
        if (input.stage case final stage?) 'stage': ApiMappers.wire(stage),
        if (input.stageData.isNotEmpty) 'stage_data': input.stageData,
        'authority': input.authority,
        'complaint_no': input.complaintNo,
        'received_on': day(input.receivedOn),
        'title': input.title,
        'procedure': input.procedure,
        'procedure_date': day(input.procedureDate),
        'patient_code': input.patientCode,
        'claim_type': ApiMappers.wire(input.claimType),
        'facts': input.facts,
      },
    );
    return getCase(created['id'] as String);
  }

  @override
  Future<CaseDocument> uploadDocument(String caseId, CaseDocument doc) async {
    final bytes = doc.bytes;
    if (bytes == null) return doc;
    for (var attempt = 1; ; attempt++) {
      try {
        // A fresh body per attempt: a multipart stream can be read only once.
        final mime = doc.mime;
        final file = MultipartFile.fromBytes(bytes, filename: doc.name, contentType: mime == null ? null : DioMediaType.parse(mime));
        final body = FormData.fromMap({'kind': ApiMappers.wire(doc.kind), 'file': file});
        final uploaded = await _api.post<Json>('/cases/$caseId/documents', body: body);
        return doc.copyWith(id: uploaded['id'] as String? ?? doc.id, bytes: null);
      } on ApiError catch (e) {
        if ((e.code != 'network_error' && e.code != 'timeout') || attempt >= uploadAttempts) rethrow;
        await Future<void>.delayed(uploadBackoff * attempt);
      }
    }
  }

  @override
  Future<void> startAnalysis(String caseId) async {
    // One key per tap, so a retry after a dropped connection doesn't start a second run.
    final key = idempotencyKey();
    await _api.post<Json>('/cases/$caseId/analysis', headers: {'Idempotency-Key': key});
  }

  /// Polls the status every [pollEvery] until the run succeeds or fails. Network blips are retried, not surfaced.
  @override
  Stream<PipelineProgress> watchPipeline(String caseId) async* {
    while (true) {
      PipelineProgress progress;
      try {
        progress = ApiMappers.progress(await _api.get<Json>('/cases/$caseId/analysis/status'));
      } on ApiError catch (e) {
        if (e.code == 'network_error' || e.code == 'timeout') {
          await Future<void>.delayed(pollEvery);
          continue;
        }
        rethrow;
      }
      yield progress;
      if (progress.finished || progress.error != null) return;
      await Future<void>.delayed(pollEvery);
    }
  }

  @override
  Future<CaseAnalysis> getAnalysis(String caseId) async => ApiMappers.analysis(caseId, await _api.get<Json>('/cases/$caseId/analysis'));

  @override
  Future<CaseDraft> getDraft(String caseId) async => ApiMappers.draft(caseId, await _api.get<Json>('/cases/$caseId/draft'));

  /// The confirmation dialog has the dentist accept lawyer access; that consent is recorded, then the case is sent.
  @override
  Future<void> submitForReview(String caseId) async {
    final me = await _api.get<Json>('/me');
    final consent = ((me['consents'] as Map?)?['lawyer_access'] as Map?)?.cast<String, dynamic>();
    if (consent != null && consent['granted'] != true) {
      await _api.post<Object?>(
        '/me/consents',
        body: {
          'consents': [
            {'type': 'lawyer_access', 'version': consent['current_version']},
          ],
        },
      );
    }
    await _api.post<Json>('/cases/$caseId/submit-review');
  }

  @override
  Future<CaseDraft> fillGaps(String caseId, Map<DraftGap, String> values) async {
    final d = await _api.post<Json>(
      '/cases/$caseId/draft/gaps',
      body: {
        'fills': [
          for (final MapEntry(key: gap, :value) in values.entries) {'field': gap.field, 'index': gap.index, 'value': value.trim()},
        ],
      },
    );
    return ApiMappers.draft(caseId, d);
  }

  @override
  Future<DentalCase> addStage(String caseId, NewStageInput input) async {
    final created = await _api.post<Json>(
      '/cases/$caseId/stages',
      body: {
        'stage': ApiMappers.wire(input.stage),
        if (input.receivedOn case final day?) 'received_on': _day(day),
        if (input.authority.trim().isNotEmpty) 'authority': input.authority.trim(),
        if (input.referenceNo.trim().isNotEmpty) 'reference_no': input.referenceNo.trim(),
        if (input.stageData.isNotEmpty) 'stage_data': input.stageData,
        if (input.notes.trim().isNotEmpty) 'notes': input.notes.trim(),
      },
    );
    return ApiMappers.dentalCase(created);
  }

  @override
  Future<DentalCase> recordOutcome(String caseId, CaseOutcome? outcome, {String note = ''}) async => ApiMappers.dentalCase(
    await _api.put<Json>(
      '/cases/$caseId/outcome',
      body: {'outcome': outcome == null ? null : ApiMappers.wire(outcome), if (note.trim().isNotEmpty) 'note': note.trim()},
    ),
  );

  static String _day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Future<RegulationSource> getSource(Citation citation) => fetchRegulationSource(_api, citation);

  /// «نص المادة» for a regulation citation (`GET /knowledge/chunks/{id}`), also used by the consultant.
  static Future<RegulationSource> fetchRegulationSource(ApiClient api, Citation citation) async {
    final id = citation.chunkId;
    if (id == null) throw const ApiError('not_found', 'نص هذه المادة غير متاح.');
    final c = await api.get<Json>('/knowledge/chunks/$id');
    return RegulationSource(
      ref: citation.ref,
      law: c['law'] as String? ?? '',
      label: c['label'] as String? ?? citation.label,
      title: c['title'] as String? ?? '',
      text: c['text'] as String? ?? '',
      score: 0,
    );
  }

  @override
  Future<DocumentFile> openDocument(String documentId) async {
    final link = await _api.get<Json>('/documents/$documentId/view-url');
    try {
      final r = await _api.dio.get<List<int>>(link['url'] as String, options: Options(responseType: ResponseType.bytes));
      final mime = (r.headers.value('content-type') ?? 'application/octet-stream').split(';').first.trim();
      return DocumentFile(bytes: Uint8List.fromList(r.data ?? const []), mime: mime, name: documentId);
    } on DioException {
      throw const ApiError('document_unavailable', 'تعذّر فتح المستند. حاول مرة أخرى.');
    }
  }

  @override
  Future<void> rate({required RatingTarget target, required String targetId, required bool useful, String? comment}) => _api.post<Json>(
    '/ratings',
    body: {
      'target_type': switch (target) {
        RatingTarget.consultAnswer => 'consultation_message',
        RatingTarget.analysis => 'analysis',
        RatingTarget.draft => 'draft_version',
      },
      'target_id': targetId,
      'useful': useful,
      if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
    },
  );
}

/// A random request key: 128 bits as hex. Built from bytes, because on the web ints are JavaScript numbers and
/// `1 << 32` is 0 there, so `nextInt(1 << 32)` threw "max must be in range 0 < max ≤ 2^32, was 0".
@visibleForTesting
String idempotencyKey([Random? random]) {
  final r = random ?? Random.secure();
  return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}
