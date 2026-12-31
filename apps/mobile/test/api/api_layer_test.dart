import 'dart:convert';
import 'dart:typed_data';

import 'package:dentlegal/features/auth/data/http_auth_repository.dart';
import 'package:dentlegal/features/auth/domain/auth_models.dart';
import 'package:dentlegal/features/auth/domain/auth_repository.dart';
import 'package:dentlegal/features/cases/data/http_cases_repository.dart';
import 'package:dentlegal/features/cases/domain/case_models.dart';
import 'package:dentlegal/features/consult/data/http_consult_repository.dart';
import 'package:dentlegal/features/consult/domain/consult_models.dart';
import 'package:dentlegal/features/credits/data/http_credits_repository.dart';
import 'package:dentlegal/features/credits/domain/credit_models.dart';
import 'package:dio/dio.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_adapter.dart';

/// The HTTP layer against recorded API shapes (apps/api/app/Modules/*/Http). Synthetic data only.
void main() {
  late MemoryTokenStore tokens;
  late FakeAdapter adapter;

  ApiClient client(Map<String, Object Function(RequestOptions r)> routes, {void Function()? onUnauthorized}) {
    adapter = FakeAdapter(routes);
    final api = ApiClient(tokens: tokens, baseUrl: 'http://api.test', onUnauthorized: onUnauthorized);
    api.dio.httpClientAdapter = adapter;
    return api;
  }

  final me = {
    'id': 'u1',
    'name': 'د. رافع الحميد',
    'phone': '+966551234417',
    'role': 'dentist',
    'needs_profile': false,
    'profile': {'specialty': 'زراعة الأسنان', 'city': 'جدة', 'facility_name': 'عيادة تجريبية', 'scfhs_license_no': '00-TEST-1'},
    'consents': {
      'terms': {'granted': true, 'current_version': '2026-11'},
      'privacy': {'granted': true, 'current_version': '2026-11'},
      'ai_processing': {'granted': false, 'current_version': '2026-11'},
      'lawyer_access': {'granted': false, 'current_version': '2026-12'},
    },
  };

  setUp(() => tokens = MemoryTokenStore());

  group('ApiClient', () {
    test('sends the app version and the bearer token, and unwraps data', () async {
      await tokens.write('tok-1');
      final api = client({
        'GET /me': (_) => {'data': me},
      });

      final data = await api.get<Json>('/me');

      expect(data['name'], 'د. رافع الحميد');
      expect(adapter.sent.single.headers['Authorization'], 'Bearer tok-1');
      expect(adapter.sent.single.headers['X-App-Version'], isNotEmpty);
    });

    test('maps the error envelope and signs out on 401', () async {
      await tokens.write('expired');
      var signedOut = false;
      final api = client({
        'GET /cases': (_) => FakeAdapter.status(429, {
          'error': {
            'code': 'rate_limited',
            'message': 'محاولات كثيرة.',
            'details': {'retry_after_s': 30},
          },
        }),
        'GET /me': (_) => FakeAdapter.status(401, {
          'error': {'code': 'unauthenticated', 'message': 'انتهت الجلسة.'},
        }),
      }, onUnauthorized: () => signedOut = true);

      await expectLater(api.get<Json>('/cases'), throwsA(isA<ApiError>().having((e) => e.retryAfterSeconds, 'retry', 30)));
      await expectLater(api.get<Json>('/me'), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'unauthenticated')));
      expect(signedOut, isTrue);
      expect(await tokens.read(), isNull);
    });
  });

  group('auth', () {
    test('login and activation store the token and map the session; errors become AuthException', () async {
      final repo = HttpAuthRepository(
        client({
          'POST /auth/login': (r) => (r.data as Map)['password'] == 'Dent-pass-2026'
              ? {
                  'data': {'token': 'tok-login', 'needs_profile': false, 'user': me},
                }
              : FakeAdapter.status(422, {
                  'error': {'code': 'invalid_credentials', 'message': 'بيانات الدخول غير صحيحة.'},
                }),
          'POST /auth/activate': (_) => {
            'data': {'token': 'tok-activated', 'needs_profile': false, 'user': me},
          },
        }),
        tokens,
        platform: 'android',
      );

      final session = await repo.login(' 0551234417 ', 'Dent-pass-2026');
      expect(await tokens.read(), 'tok-login');
      expect(session.profile?.facility, 'عيادة تجريبية');
      final sent = adapter.bodies('POST', '/auth/login').single;
      expect(sent['login'], '0551234417');
      expect(sent['device'], {'platform': 'android', 'app_version': isNotEmpty});
      await expectLater(repo.login('0551234417', 'wrong'), throwsA(isA<AuthException>().having((e) => e.code, 'code', 'invalid_credentials')));

      await repo.activate('551234417', 'ABCD-2345', 'New-pass-2027');
      expect(await tokens.read(), 'tok-activated');
      expect(adapter.bodies('POST', '/auth/activate').single, containsPair('code', 'ABCD-2345'));
    });

    test('profile completion records the current consent versions', () async {
      await tokens.write('tok');
      final repo = HttpAuthRepository(
        client({
          'PUT /me/profile': (_) => {'data': me},
          'GET /me': (_) => {'data': me},
          'POST /me/consents': (_) => {'data': {}},
        }),
        tokens,
        platform: 'ios',
      );

      await repo.completeProfile(
        const DentistProfile(name: 'د. رافع الحميد', specialty: 'زراعة الأسنان', city: 'جدة', facility: 'عيادة تجريبية'),
        acceptedTerms: true,
        acceptedAiProcessing: true,
      );

      expect(adapter.bodies('POST', '/me/consents').single['consents'], [
        {'type': 'terms', 'version': '2026-11'},
        {'type': 'privacy', 'version': '2026-11'},
        {'type': 'ai_processing', 'version': '2026-11'},
      ]);
      expect(adapter.bodies('PUT', '/me/profile').single['scfhs_license_no'], isNull);
    });

    test('restore: no token → null; a revoked token is dropped', () async {
      final repo = HttpAuthRepository(
        client({
          'GET /me': (_) => FakeAdapter.status(401, {
            'error': {'code': 'unauthenticated', 'message': 'x'},
          }),
        }),
        tokens,
        platform: 'ios',
      );
      expect(await repo.restore(), isNull);
      expect(adapter.sent, isEmpty);

      await tokens.write('revoked');
      expect(await repo.restore(), isNull);
      expect(await tokens.read(), isNull);
    });
  });

  group('cases', () {
    test('idempotency keys are 128-bit hex and differ per call (also on the web, where 1 << 32 is 0)', () {
      final a = idempotencyKey();
      expect(a, matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(idempotencyKey(), isNot(a));
    });

    final caseJson = {
      'id': 'c1',
      'code': 'DL-2026-0001',
      'title': 'شكوى تنميل بعد زراعة',
      'case_type': 'official_notice',
      'claim_type': 'compensation',
      'authority': 'الشؤون الصحية بجدة',
      'status': 'ai_ready',
      'received_on': '2026-11-01',
      'created_at': '2026-11-02T08:00:00Z',
      'updated_at': '2026-11-03T08:00:00Z',
      'risk': 'medium',
      'position_strength': 72,
      'lawyer_name': null,
      'documents': [
        {'id': 'd1', 'kind': 'complaint_letter', 'name': 'letter.pdf', 'mime': 'application/pdf', 'size_bytes': 2048000, 'page_count': 2, 'low_quality': false},
      ],
    };

    test('maps cases with snake_case enums', () async {
      final repo = HttpCasesRepository(
        client({
          'GET /cases/c1': (_) => {'data': caseJson},
        }),
      );

      final c = await repo.getCase('c1');

      expect(c.caseType, CaseType.officialNotice);
      expect(c.status, CaseStatus.aiReady);
      expect(c.risk, RiskLevel.medium);
      expect(c.documents.single.ref, 'D1');
      expect(c.documents.single.kind, DocumentKind.complaintLetter);
      expect(c.documents.single.sizeLabel, '2.0 م.ب');
    });

    test('stages, outcome and draft gaps: mapping and request bodies', () async {
      final stageCase = {
        ...caseJson,
        'status': 'approved',
        'stages': [
          {
            'id': 'c1',
            'no': 1,
            'code': 'DL-2026-0001',
            'stage': 'report_statement',
            'status': 'approved',
            'received_on': '2026-11-01',
            'approved_at': '2026-11-05T08:00:00Z',
          },
          {'id': 'c2', 'no': 2, 'code': 'DL-2026-0001-2', 'stage': 'settlement', 'status': 'draft', 'received_on': '2026-11-20', 'approved_at': null},
        ],
        'outcome': {'value': 'settled', 'note': 'تسوية ودية', 'recorded_at': '2026-12-01T08:00:00Z'},
        'stage': 'report_statement',
        'stage_data': {'investigation_date': '2026-11-02', 'unknown': null},
        'requirements': [
          {'key': 'complaint', 'label': 'صورة البلاغ أو الشكوى', 'required': true},
        ],
        'actions': {
          'can_add_stage': false,
          'next_stages': ['court_memo', 'not_a_stage'],
          'can_record_outcome': true,
          'can_upload_documents': false,
          'outcome_options': ['settled', 'acquitted', 'liability_found'],
        },
      };
      final repo = HttpCasesRepository(
        client({
          'GET /cases/c1': (_) => {'data': stageCase},
          'POST /cases/c1/stages': (_) => (
            201,
            {
              'data': {...caseJson, 'id': 'c2', 'root_case_id': 'c1', 'stage': 'conviction_appeal', 'status': 'draft'},
            },
          ),
          'PUT /cases/c1/outcome': (_) => {'data': stageCase},
          'POST /cases': (_) => (
            201,
            {
              'data': {'id': 'c1'},
            },
          ),
          'POST /cases/c2/draft/gaps': (_) => {
            'data': {
              'draft_id': 'dr2',
              'status': 'ai_generated',
              'version': {'id': 'v2', 'no': 2, 'author': 'dentist', 'title': 'إفادة', 'sections': []},
              'gaps': [
                {'field': 'intro', 'index': 1, 'before': 'السن رقم', 'after': 'في الفك العلوي'},
              ],
              'can_fill_gaps': true,
            },
          },
        }),
      );

      final c = await repo.getCase('c1');
      expect(c.stages.map((s) => s.stage), [CaseStage.reportStatement, CaseStage.settlement]);
      expect(c.latestStage?.id, 'c2');
      expect(c.outcome?.outcome, CaseOutcome.settled);
      expect(c.outcome?.note, 'تسوية ودية');
      expect(c.stageData, {'investigation_date': '2026-11-02'});
      expect(c.requirements.single.required, isTrue);
      expect(c.nextStages, [CaseStage.courtMemo]);
      expect(c.outcomeOptions, [CaseOutcome.settled, CaseOutcome.acquitted], reason: 'unknown values are dropped');
      expect(c.canUploadDocuments, isFalse);
      expect(c.canRecordOutcome, isTrue);
      expect(c.canAddStage, isFalse);

      final created = await repo.addStage(
        'c1',
        NewStageInput(
          stage: CaseStage.convictionAppeal,
          receivedOn: DateTime(2026, 11, 20),
          authority: ' المحكمة العامة بجدة ',
          referenceNo: ' 7/1448 ',
          notes: '  ',
          stageData: const {'judgment_date': '2026-11-18', 'judgment_summary': 'إلزام بالتعويض'},
        ),
      );
      await repo.addStage('c1', const NewStageInput(stage: CaseStage.settlement));
      await repo.createCase(
        NewCaseInput(
          caseType: CaseType.complaint,
          stage: CaseStage.courtMemo,
          stageData: const {'hearing_date': '2027-01-05'},
          authority: 'المحكمة العامة بالرياض',
          complaintNo: '5512/1448',
          receivedOn: DateTime(2026, 12, 1),
          title: 'شكوى ألم بعد علاج عصب',
          procedure: 'علاج عصب',
          procedureDate: DateTime(2026, 9, 1),
          patientCode: 'P-0193',
          claimType: ClaimType.compensation,
          facts: 'وقائع مختصرة للاختبار بلا بيانات حقيقية.',
        ),
      );
      final sent = adapter.bodies('POST', '/cases').single as Map;
      expect(sent['stage'], 'court_memo');
      expect(sent['stage_data'], {'hearing_date': '2027-01-05'});
      expect(created.rootCaseId, 'c1');
      expect(created.stage, CaseStage.convictionAppeal);
      expect(adapter.bodies('POST', '/cases/c1/stages'), [
        {
          'stage': 'conviction_appeal',
          'received_on': '2026-11-20',
          'authority': 'المحكمة العامة بجدة',
          'reference_no': '7/1448',
          'stage_data': {'judgment_date': '2026-11-18', 'judgment_summary': 'إلزام بالتعويض'},
        },
        {'stage': 'settlement'},
      ]);

      await repo.recordOutcome('c1', CaseOutcome.convicted, note: 'غرامة');
      await repo.recordOutcome('c1', null);
      expect(adapter.bodies('PUT', '/cases/c1/outcome'), [
        {'outcome': 'convicted', 'note': 'غرامة'},
        {'outcome': null},
      ]);

      const gap = DraftGap(field: 'sections.0.paragraphs.2', index: 0, before: 'أ', after: 'ب');
      final d = await repo.fillGaps('c2', {gap: ' 2026-10-01 '});
      expect(adapter.bodies('POST', '/cases/c2/draft/gaps').single, {
        'fills': [
          {'field': 'sections.0.paragraphs.2', 'index': 0, 'value': '2026-10-01'},
        ],
      });
      expect(d.gaps.single.field, 'intro');
      expect(d.gaps.single.before, 'السن رقم');
      expect(d.canFillGaps, isTrue);
    });

    test('pipeline polling stops when the run succeeds', () async {
      var calls = 0;
      final repo = HttpCasesRepository(
        client({
          'GET /cases/c1/analysis/status': (_) {
            calls++;
            return {
              'data': {
                'status': calls < 2 ? 'running' : 'succeeded',
                'steps': [
                  {'key': 'ocr', 'status': 'done'},
                  {'key': 'masking', 'status': calls < 2 ? 'running' : 'done'},
                ],
              },
            };
          },
        }),
        pollEvery: Duration.zero,
      );

      final progress = await repo.watchPipeline('c1').toList();

      expect(progress, hasLength(2));
      expect(progress.first.steps[PipelineStep.masking], PipelineStepState.running);
      expect(progress.last.finished, isTrue);
    });

    test('analysis and draft carry the ids used for ratings and the chunk ids behind citations', () async {
      final repo = HttpCasesRepository(
        client({
          'GET /cases/c1/analysis': (_) => {
            'data': {
              'id': 'a1',
              'position_strength': 72,
              'risk_level': 'medium',
              'summary': 'موقف قابل للدفاع.',
              'sources_sufficient': true,
              'strengths': [
                {
                  'text': 'إقرار موقّع',
                  'citations': [
                    {'ref': 'S1', 'kind': 'knowledge', 'chunk_id': 412, 'label': 'المادة 19', 'verified': true},
                  ],
                },
              ],
              'weaknesses': [
                {'text': 'لا توجد تعليمات مكتوبة', 'severity': 'high', 'citations': []},
              ],
              'recommended_actions': [
                {'text': 'إبلاغ شركة التأمين', 'urgency': 'before_hearing', 'citations': []},
              ],
              'sources': [
                {'ref': 'S1', 'chunk_id': 412, 'law': 'نظام مزاولة المهن الصحية', 'label': 'المادة 19', 'title': 'الموافقة', 'text': 'نص', 'score': 0.81},
              ],
            },
          },
          'GET /cases/c1/draft': (_) => {
            'data': {
              'draft_id': 'dr1',
              'status': 'approved',
              'version': {
                'id': 'v3',
                'no': 3,
                'author': 'lawyer',
                'title': 'إفادة الممارس الصحي',
                'addressee': 'سعادة المدير',
                'salutation': 'السلام عليكم',
                'intro': {'text': 'أتقدم أنا د. رافع', 'legal_claim': false, 'citations': []},
                'sections': [
                  {
                    'kind': 'defenses',
                    'heading': 'ثانيًا: الدفوع',
                    'paragraphs': [
                      {
                        'text': 'دفع',
                        'legal_claim': true,
                        'citations': [
                          {'ref': 'S1', 'chunk_id': 412, 'verified': true},
                        ],
                      },
                    ],
                  },
                ],
                'closing': 'وتقبلوا التحية',
                'attachments': ['صورة الإقرار'],
              },
              'approval': {'approved_at': '2026-11-20T10:00:00Z', 'approved_by': 'أ. سارة'},
            },
          },
        }),
      );

      final a = await repo.getAnalysis('c1');
      final d = await repo.getDraft('c1');

      expect(a.id, 'a1');
      expect(a.strengths.single.citations.single.chunkId, 412);
      expect(a.weaknesses.single.severity, RiskLevel.high);
      expect(a.actions.single.urgency, Urgency.beforeHearing);
      expect(a.sources.single.score, 0.81);
      expect(d.versionId, 'v3');
      expect(d.byLawyer, isTrue);
      expect(d.approvedBy, 'أ. سارة');
      expect(d.sections.single.paragraphs.single.unsupported, isFalse);
    });

    test('sending for review records the lawyer-access consent first; ratings use the API target names', () async {
      final repo = HttpCasesRepository(
        client({
          'GET /me': (_) => {'data': me},
          'POST /me/consents': (_) => {'data': {}},
          'POST /cases/c1/submit-review': (_) => {
            'data': {'status': 'lawyer_review'},
          },
          'POST /ratings': (_) => {'data': {}},
        }),
      );

      await repo.submitForReview('c1');
      await repo.rate(target: RatingTarget.draft, targetId: 'v3', useful: true, comment: '  ');

      expect(adapter.bodies('POST', '/me/consents').single['consents'], [
        {'type': 'lawyer_access', 'version': '2026-12'},
      ]);
      expect(adapter.sent.map((r) => r.uri.path).toList(), ['/api/v1/me', '/api/v1/me/consents', '/api/v1/cases/c1/submit-review', '/api/v1/ratings']);
      expect(adapter.bodies('POST', '/ratings').single, {'target_type': 'draft_version', 'target_id': 'v3', 'useful': true});
    });
  });

  test('a document opens from its signed link into memory', () async {
    final repo = HttpCasesRepository(
      client({
        'GET /documents/d1/view-url': (_) => {
          'data': {'url': 'http://api.test/api/v1/documents/d1/file?expires=1&u=x&signature=abc', 'expires_at': '2026-11-23T10:05:00Z'},
        },
        'GET /documents/d1/file': (r) {
          expect(r.uri.queryParameters['signature'], 'abc');
          return {'pdf': 'bytes'};
        },
      }),
    );

    final f = await repo.openDocument('d1');

    expect(f.mime, 'application/json'); // the fake adapter answers JSON; the API sends the file's own type
    expect(f.bytes, isNotEmpty);
  });

  group('consultant', () {
    Map<String, Object?> answer(String status) => {
      'data': {
        'id': 'm2',
        'role': 'assistant',
        'consultation_id': 't1',
        'status': status,
        'error': status == 'failed' ? 'ai_unavailable' : null,
        'answer': status == 'pending' || status == 'failed'
            ? null
            : {
                'paragraphs': [
                  {
                    'text': 'نعم، بالقدر اللازم.',
                    'citations': [
                      {'ref': 'S1', 'kind': 'knowledge', 'chunk_id': 7, 'label': 'المادة 21', 'verified': true},
                    ],
                  },
                  {
                    'text': 'ويُنصح باستخدام رمز المريض.',
                    'citations': [
                      {'ref': 'S1', 'kind': 'knowledge', 'chunk_id': 7, 'label': 'المادة 21', 'verified': true},
                    ],
                  },
                ],
              },
      },
    };

    test('asks, polls until answered, then follows up in the same thread', () async {
      var polls = 0;
      final repo = HttpConsultRepository(
        client({
          'POST /consultations': (_) => answer('pending'),
          'POST /consultations/t1/messages': (_) => answer('pending'),
          'GET /consultation-messages/m2': (_) => answer(++polls < 2 ? 'pending' : 'answered'),
        }),
        pollEvery: Duration.zero,
      );

      // The chat passes its messages including the question just typed.
      const q1 = ConsultMessage(id: 'q0', fromDentist: true, text: 'هل يحق لي الإفصاح؟');
      final m = await repo.ask(q1.text, history: const [q1]);
      await repo.ask(
        'وما الحد المسموح؟',
        history: [
          q1,
          m,
          const ConsultMessage(id: 'q1', fromDentist: true, text: 'وما الحد المسموح؟'),
        ],
      );

      expect(m.text, 'نعم، بالقدر اللازم.\n\nويُنصح باستخدام رمز المريض.');
      expect(m.citations.single.chunkId, 7, reason: 'each source once');
      expect(adapter.bodies('POST', '/consultations/t1/messages'), hasLength(1));
    });

    test('a failed answer surfaces as an ApiError', () async {
      final repo = HttpConsultRepository(
        client({'POST /consultations': (_) => answer('pending'), 'GET /consultation-messages/m2': (_) => answer('failed')}),
        pollEvery: Duration.zero,
      );

      await expectLater(repo.ask('سؤال', history: const []), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'ai_unavailable')));
    });

    test('shows the answer as it is written, each new text once', () async {
      final partials = ['نعم،', 'نعم،', 'نعم، بالقدر اللازم.'];
      var polls = 0;
      final repo = HttpConsultRepository(
        client({
          'POST /consultations': (_) => answer('pending'),
          'GET /consultation-messages/m2': (_) {
            if (polls >= partials.length) return answer('answered');
            final pending = answer('pending');
            (pending['data']! as Map<String, Object?>)['partial_text'] = partials[polls++];
            return pending;
          },
        }),
        pollEvery: Duration.zero,
      );
      final seen = <String>[];

      final m = await repo.ask('هل يحق لي الإفصاح؟', history: const [], onPartial: seen.add);

      expect(seen, ['نعم،', 'نعم، بالقدر اللازم.']);
      expect(m.citations, isNotEmpty, reason: 'sources come with the full answer');
    });

    test('a case thread keeps answered questions and resumes a pending answer', () async {
      final repo = HttpConsultRepository(
        client({
          'GET /cases/c1/questions': (_) => {
            'data': {
              'id': 't9',
              'case_id': 'c1',
              'messages': [
                {'id': 'u1', 'role': 'user', 'text': 'ما أقوى نقطة؟'},
                (answer('answered')['data']! as Map<String, Object?>),
                {'id': 'u2', 'role': 'user', 'text': 'وما الذي ينقص الملف؟'},
                {...(answer('pending')['data']! as Map<String, Object?>), 'id': 'm3'},
              ],
            },
          },
          'GET /consultation-messages/m3': (_) => {
            'data': {...(answer('answered')['data']! as Map<String, Object?>), 'id': 'm3'},
          },
        }),
        pollEvery: Duration.zero,
      );

      final thread = await repo.caseThread('c1');
      final resumed = await repo.awaitAnswer(thread.pendingAnswerId!);

      expect(thread.messages.map((m) => m.fromDentist), [true, false, true]);
      expect(thread.pendingAnswerId, 'm3');
      expect(resumed.id, 'm3');
    });

    test('asking about a case before its analysis is refused with analysis_required', () async {
      final repo = HttpConsultRepository(
        client({
          'POST /cases/c1/questions': (_) => FakeAdapter.status(409, {
            'error': {'code': 'analysis_required', 'message': 'يمكن طرح الأسئلة عن القضية بعد اكتمال تحليلها.'},
          }),
        }),
        pollEvery: Duration.zero,
      );

      await expectLater(repo.askAboutCase('c1', 'سؤال عن القضية'), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'analysis_required')));
    });
  });

  group('uploads on a weak network', () {
    final bytes = Uint8List.fromList(utf8.encode('%PDF-1.7 synthetic'));
    const doc = CaseDocument(id: 'local-1', ref: '', name: 'letter.pdf', kind: DocumentKind.complaintLetter, pages: 1, sizeLabel: '1 ك.ب');

    test('a dropped connection is retried, with a fresh file body each time', () async {
      var tries = 0;
      final repo = HttpCasesRepository(
        client({
          'POST /cases/c1/documents': (r) {
            final file = (r.data as FormData).files.single;
            expect((file.key, file.value.filename, file.value.contentType.toString()), ('file', 'letter.pdf', 'application/pdf'));
            if (++tries < 3) throw DioException.connectionError(requestOptions: r, reason: 'reset');
            return FakeAdapter.status(201, {
              'data': {'id': 'd9'},
            });
          },
        }),
        uploadBackoff: Duration.zero,
      );

      final uploaded = await repo.uploadDocument('c1', doc.copyWith(bytes: bytes, mime: 'application/pdf'));

      expect(tries, 3);
      expect(uploaded.id, 'd9');
      expect(uploaded.bytes, isNull);
    });

    test('gives up after the last attempt, and does not retry a refused file', () async {
      var tries = 0;
      final failing = HttpCasesRepository(
        client({
          'POST /cases/c1/documents': (r) {
            tries++;
            throw DioException.connectionError(requestOptions: r, reason: 'reset');
          },
        }),
        uploadBackoff: Duration.zero,
      );
      await expectLater(failing.uploadDocument('c1', doc.copyWith(bytes: bytes, mime: 'application/pdf')), throwsA(isA<ApiError>()));
      expect(tries, 3);

      tries = 0;
      final refusing = HttpCasesRepository(
        client({
          'POST /cases/c1/documents': (_) {
            tries++;
            return FakeAdapter.status(422, {
              'error': {'code': 'validation_failed', 'message': 'نوع الملف غير مدعوم.'},
            });
          },
        }),
        uploadBackoff: Duration.zero,
      );
      await expectLater(refusing.uploadDocument('c1', doc.copyWith(bytes: bytes, mime: 'application/pdf')), throwsA(isA<ApiError>()));
      expect(tries, 1);
    });
  });

  group('HttpCreditsRepository', () {
    test('reads the balance and pages through the history', () async {
      final repo = HttpCreditsRepository(
        client({
          'GET /me/credits': (_) => {
            'data': {
              'allowance': 1000,
              'allowance_used': 76.55,
              'allowance_remaining': 923.45,
              'addons': 1100,
              'addons_used': 0,
              'addons_remaining': 1100,
              'held': 0,
              'balance': 2023.45,
              'available': 2023.45,
              'used': 76.55,
              'credit_usd': 0.01,
              'holds': {'consult': 75, 'case': 400},
            },
          },
          'GET /me/credits/history': (r) => r.queryParameters['cursor'] == null
              ? {
                  'data': [
                    {'id': 't2', 'type': 'usage', 'created_at': '2026-12-17T10:00:00Z', 'amount': -2.5, 'balance_after': 2023.45, 'operation': 'consult'},
                  ],
                  'meta': {'next_cursor': 'c2'},
                }
              : {
                  'data': [
                    {'id': 't1', 'type': 'allowance', 'created_at': '2026-12-01T10:00:00Z', 'amount': 1000, 'balance_after': 1000},
                  ],
                  'meta': {'next_cursor': null},
                },
        }),
      );

      final balance = await repo.balance();
      expect(balance.available, 2023.45);
      expect(balance.addons, 1100);
      expect(balance.caseHold, 400);

      final first = await repo.history();
      expect(first.lines.single.type, CreditLineType.usage);
      expect(first.nextCursor, 'c2');
      final second = await repo.history(cursor: 'c2');
      expect(second.lines.single.id, 't1');
      expect(second.nextCursor, isNull);
    });
  });
}
