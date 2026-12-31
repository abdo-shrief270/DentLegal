import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/lifecycle/data/http_lifecycle_repository.dart';
import 'package:dental_consent/features/lifecycle/domain/lifecycle_models.dart';
import 'package:dental_consent/features/signing/data/http_signing_repository.dart';
import 'package:dio/dio.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_adapter.dart';

/// The §12 HTTP repositories against the contract's request and response shapes: finalize (body and
/// `Idempotency-Key`), cancel-session, verify-password, the signed document, files, verification, withdrawal,
/// addendum and corrected consent. Synthetic data.
void main() {
  late FakeAdapter adapter;

  ApiClient api(Map<String, Object Function(RequestOptions r)> routes) {
    adapter = FakeAdapter(routes);
    final client = ApiClient(tokens: MemoryTokenStore(), baseUrl: 'http://api.test');
    client.dio.httpClientAdapter = adapter;
    return client;
  }

  const id = '0193f6a2-7c1e-7000-8000-00000000c001';
  const base = '/dc/consents/$id';

  Map<String, Object?> consentJson({String status = 'signed', String kind = 'treatment', Map<String, Object?> extra = const {}}) => {
    'id': id,
    'number': 'DC-2026-000123',
    'kind': kind,
    'status': status,
    'patient': {'id': 'p-1', 'full_name': 'سارة خالد التجريبية'},
    'procedures_count': 1,
    'ga_consent_id': null,
    'parent_id': null,
    'created_at': '2026-12-19T08:30:00Z',
    'updated_at': '2026-12-19T09:31:00Z',
    'doctor': {'id': 'd-1', 'name': 'د. أحمد التجريبي'},
    'clinic': {'id': 'cl-1', 'name_ar': 'عيادة تجريبية', 'name_en': 'Demo Clinic', 'timezone': 'Asia/Dubai'},
    'procedures': [],
    'current_revision_no': 2,
    'signed_at': '2026-12-19T09:31:00Z',
    'verification_code': 'DCV-7K2M9QX4TZ',
    'pdf_sha256': 'ab' * 32,
    'finalized_by': {'id': 'd-1', 'name': 'د. أحمد التجريبي'},
    'withdrawn_at': null,
    'superseded_at': null,
    'superseded_by_id': null,
    'children': [
      {'id': 'c-ga', 'number': 'DC-2026-000123-GA', 'kind': 'ga', 'status': 'signed'},
      {'id': 'c-w', 'number': 'DC-2026-000130', 'kind': 'withdrawal', 'status': 'draft'},
    ],
    ...extra,
  };

  group('signing (§12.1)', () {
    test('finalize sends the confirmed revision and hash with an Idempotency-Key and reads the signed record', () async {
      final repo = HttpSigningRepository(
        api({
          'POST $base/finalize': (_) => {'data': consentJson()},
        }),
      );
      final c = await repo.finalize(id, revisionNo: 2, documentSha256: 'cd' * 32, idempotencyKey: 'key-1');
      expect(adapter.bodies('POST', '/finalize').single, {'revision_no': 2, 'document_sha256': 'cd' * 32});
      expect(adapter.sent.single.headers['Idempotency-Key'], 'key-1');
      expect(c.summary.status, ConsentStatus.signed);
      expect(c.verificationCode, 'DCV-7K2M9QX4TZ');
      expect(c.finalizedByName, 'د. أحمد التجريبي');
      expect(c.clinicTimezone, 'Asia/Dubai');
      expect(c.signedAt, DateTime.utc(2026, 12, 19, 9, 31));
      expect([for (final ch in c.children) (ch.kind, ch.status)], [(ConsentKind.ga, ConsentStatus.signed), (ConsentKind.withdrawal, ConsentStatus.draft)]);
    });

    test('pdf_failed (502) stays an ApiError with its code and status', () async {
      final repo = HttpSigningRepository(
        api({
          'POST $base/finalize': (_) => FakeAdapter.status(502, {
            'error': {'code': 'pdf_failed', 'message': 'تعذّر إنشاء الملف.'},
          }),
        }),
      );
      await expectLater(
        repo.finalize(id, revisionNo: 1, documentSha256: 'a' * 64, idempotencyKey: 'k'),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'pdf_failed').having((e) => e.status, 'status', 502)),
      );
    });

    test('cancel-session posts with no body; verify-password posts the password and accepts a 204', () async {
      final repo = HttpSigningRepository(
        api({
          'POST $base/cancel-session': (_) => {
            'data': {'consent_id': id, 'status': 'draft'},
          },
          'POST /dc/me/verify-password': (r) => FakeAdapter.status(204, null),
        }),
      );
      await repo.cancelSession(id);
      await repo.verifyPassword('Synthetic-pass-1');
      expect(adapter.count('POST', '/cancel-session'), 1);
      expect(adapter.bodies('POST', '/dc/me/verify-password').single, {'password': 'Synthetic-pass-1'});
    });

    test('a wrong password is 422 password_incorrect', () async {
      final repo = HttpSigningRepository(
        api({
          'POST /dc/me/verify-password': (_) => FakeAdapter.status(422, {
            'error': {'code': 'password_incorrect', 'message': 'كلمة المرور غير صحيحة.'},
          }),
        }),
      );
      await expectLater(repo.verifyPassword('x'), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'password_incorrect')));
    });
  });

  group('after signing (§12.1, §12.3)', () {
    test('document: the snapshot with `signed` and a follow-up header naming its parent', () async {
      final repo = HttpLifecycleRepository(
        api({
          'GET $base/document': (_) => {
            'data': {
              'consent_id': id,
              'number': 'DC-2026-000130',
              'revision_no': 1,
              'layout': 'side_by_side',
              'watermark': null,
              'header': {
                'clinic': {'name_ar': 'عيادة تجريبية', 'name_en': 'Demo Clinic', 'logo': null},
                'doctor': {'name': 'د. أحمد التجريبي', 'licence_no': null},
                'patient': {'full_name': 'سارة خالد التجريبية', 'national_id': '1000000001'},
                'date': '2026-12-19',
                'title_ar': 'إقرار سحب الموافقة',
                'title_en': 'Withdrawal of consent',
                'procedures': [],
                'parent': {'number': 'DC-2026-000123', 'signed_at': '2026-12-18T07:00:00Z'},
              },
              'blocks': [],
              'signed': {'signed_at': '2026-12-19T09:31:00Z', 'verification_code': 'DCV-7K2M9QX4TZ', 'pdf_sha256': 'ab' * 32},
            },
          },
        }),
      );
      final d = await repo.document(id);
      expect(d.header.parentNumber, 'DC-2026-000123');
      expect(d.header.parentSignedAt, DateTime.utc(2026, 12, 18, 7));
      expect(d.signed?.verificationCode, 'DCV-7K2M9QX4TZ');
      expect(adapter.sent.single.method, 'GET', reason: 'no preview event: a GET, not the preview POST');
    });

    test('files and verification', () async {
      final repo = HttpLifecycleRepository(
        api({
          'GET $base/files': (_) => {
            'data': [
              {'id': 'f-1', 'kind': 'final_pdf', 'size': 48211, 'sha256': 'ab' * 32, 'created_at': '2026-12-19T09:31:00Z', 'url': 'http://api.test/f/1?s=x'},
              {'id': 'f-2', 'kind': 'json_export', 'size': 3120, 'sha256': 'cd' * 32, 'created_at': '2026-12-19T09:31:00Z', 'url': 'http://api.test/f/2?s=y'},
            ],
          },
          'GET $base/verification': (_) => {
            'data': {
              'number': 'DC-2026-000123',
              'signed_at': '2026-12-19T09:31:00Z',
              'verification_code': 'DCV-7K2M9QX4TZ',
              'stored_sha256': 'ab' * 32,
              'computed_sha256': 'ab' * 32,
              'matches': true,
              'chain_ok': false,
            },
          },
        }),
      );
      final files = await repo.files(id);
      expect([for (final f in files) (f.kind, f.size)], [(ConsentFileKind.finalPdf, 48211), (ConsentFileKind.jsonExport, 3120)]);
      final v = await repo.verification(id);
      expect((v.matches, v.chainOk, v.ok), (true, false, false));
    });

    test('an expired file link (403) is file_link_failed', () async {
      final repo = HttpLifecycleRepository(
        api({
          'GET /f/1': (_) => FakeAdapter.status(403, {
            'error': {'code': 'invalid_signature', 'message': '…'},
          }),
        }),
      );
      const link = ConsentFileLink(id: 'f-1', kind: ConsentFileKind.finalPdf, size: 1, url: 'http://api.test/f/1?s=x');
      await expectLater(repo.download(link), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'file_link_failed')));
    });

    test('withdrawal sends the reason only when given; addendum sends its three fields', () async {
      final repo = HttpLifecycleRepository(
        api({
          'POST $base/withdrawal': (_) => FakeAdapter.status(201, {'data': consentJson(status: 'draft', kind: 'withdrawal')}),
          'POST $base/addendum': (_) => FakeAdapter.status(201, {'data': consentJson(status: 'draft', kind: 'addendum')}),
        }),
      );
      final w = await repo.withdrawal(id, reason: '  رغبة المريض ');
      await repo.withdrawal(id, reason: '  ');
      expect(adapter.bodies('POST', '/withdrawal'), [
        {'reason': 'رغبة المريض'},
        <String, Object?>{},
      ]);
      expect(w.summary.kind, ConsentKind.withdrawal);
      final a = await repo.addendum(id, const AddendumInput(textAr: ' نص تجريبي ', textEn: '', reason: 'توضيح'));
      expect(adapter.bodies('POST', '/addendum').single, {'text_ar': 'نص تجريبي', 'reason': 'توضيح'});
      expect(a.summary.kind, ConsentKind.addendum);
    });

    test('correction: the create body without patient_id, with an Idempotency-Key', () async {
      final repo = HttpLifecycleRepository(
        api({
          'POST $base/correction': (_) => FakeAdapter.status(201, {
            'data': consentJson(status: 'draft', extra: {'supersedes_id': 'old-1'}),
          }),
        }),
      );
      final c = await repo.correction(
        id,
        const NewConsent(
          patientId: 'p-1',
          procedures: [
            NewConsentProcedure(
              procedureId: 'pr-1',
              placeholders: ProcedurePlaceholders(tooth: '36'),
            ),
          ],
          localAnaesthesia: true,
        ),
        idempotencyKey: 'key-c',
      );
      final body = adapter.bodies('POST', '/correction').single as Map;
      expect(body.containsKey('patient_id'), isFalse);
      expect(body['procedures'], [
        {
          'procedure_id': 'pr-1',
          'placeholders': {'tooth': '36', 'area': null},
        },
      ]);
      expect(adapter.sent.single.headers['Idempotency-Key'], 'key-c');
      expect(c.supersedesId, 'old-1');
    });

    test('409 withdrawal_exists keeps details.consent_id', () async {
      final repo = HttpLifecycleRepository(
        api({
          'POST $base/withdrawal': (_) => FakeAdapter.status(409, {
            'error': {
              'code': 'withdrawal_exists',
              'message': '…',
              'details': {'consent_id': 'c-w'},
            },
          }),
        }),
      );
      await expectLater(repo.withdrawal(id), throwsA(isA<ApiError>().having((e) => e.details['consent_id'], 'id', 'c-w')));
    });
  });
}
