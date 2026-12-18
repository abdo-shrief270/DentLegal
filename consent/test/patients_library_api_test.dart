import 'package:dental_consent/features/library/data/http_library_repository.dart';
import 'package:dental_consent/features/library/domain/library_models.dart';
import 'package:dental_consent/features/patients/data/http_patient_repository.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dio/dio.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_adapter.dart';

/// The patient and library HTTP repositories against the shapes of docs/dental-consent-api.md §4–§5. Synthetic data.
void main() {
  late FakeAdapter adapter;

  ApiClient client(Map<String, Object Function(RequestOptions r)> routes) {
    adapter = FakeAdapter(routes);
    final api = ApiClient(tokens: MemoryTokenStore(), baseUrl: 'http://api.test');
    api.dio.httpClientAdapter = adapter;
    return api;
  }

  Map<String, Object?> patientJson(String id, {String? last4 = '5678', String? fileNo = 'F-10442', int consents = 2}) => {
    'id': id,
    'full_name': 'محمد عبدالله القحطاني',
    'identifiers': [
      if (last4 != null) {'type': 'national_id', 'last4': last4},
      if (fileNo != null) {'type': 'medical_file_no', 'value': fileNo},
      {'type': 'something_new', 'value': 'x'},
    ],
    'consents_count': consents,
    'created_at': '2026-12-01T09:30:00Z',
  };

  group('patients', () {
    test('search sends q and maps the identifiers: national ID as last 4 only, the file number in full', () async {
      final repo = HttpPatientRepository(
        client({
          'GET /dc/patients/search': (r) => {
            'data': [patientJson('p1'), patientJson('p2', last4: null, fileNo: null, consents: 0)],
            'meta': {'next_cursor': null},
          },
        }),
      );

      final list = await repo.search('1012345678');
      expect(adapter.sent.single.uri.queryParameters, {'q': '1012345678'});
      expect(adapter.sent.single.uri.path, '/api/v1/dc/patients/search');
      expect(
        list.first,
        Patient(
          id: 'p1',
          fullName: 'محمد عبدالله القحطاني',
          nationalIdLast4: '5678',
          fileNo: 'F-10442',
          consentsCount: 2,
          createdAt: DateTime.utc(2026, 12, 1, 9, 30),
        ),
      );
      expect(list.first.maskedNationalId, '•••• 5678');
      expect(list.last.maskedNationalId, isNull);
      expect(list.last.fileNo, isNull);
      expect(list.last.consentsCount, 0);
    });

    test('get reads one patient', () async {
      final repo = HttpPatientRepository(
        client({
          'GET /dc/patients/p-7': (_) => {'data': patientJson('p-7')},
        }),
      );
      expect((await repo.get('p-7')).id, 'p-7');
    });

    test('match sends only the filled fields and maps the three outcomes', () async {
      final repo = HttpPatientRepository(
        client({
          'POST /dc/patients/match': (_) => {
            'data': {
              'national_id_match': patientJson('p1'),
              'file_no_match': null,
              'name_matches': [patientJson('p2'), patientJson('p3')],
            },
          },
        }),
      );

      final m = await repo.match(const NewPatient(fullName: 'محمد القحطاني', nationalId: '1012345678'));
      expect(adapter.bodies('POST', '/dc/patients/match').single, {'full_name': 'محمد القحطاني', 'national_id': '1012345678'});
      expect(m.nationalIdMatch?.id, 'p1');
      expect(m.fileNoMatch, isNull);
      expect(m.nameMatches.map((p) => p.id), ['p2', 'p3']);
      expect(m.isEmpty, isFalse);
      expect(PatientMatch.fromJson(const {'national_id_match': null, 'file_no_match': null, 'name_matches': []}).isEmpty, isTrue);
    });

    test('create posts the fields and confirm_file_no_duplicate only when confirming', () async {
      final repo = HttpPatientRepository(
        client({
          'POST /dc/patients': (_) => FakeAdapter.status(201, {'data': patientJson('p-new', consents: 0)}),
        }),
      );

      final created = await repo.create(const NewPatient(fullName: 'سارة خالد', fileNo: 'F-20931'));
      expect(created.id, 'p-new');
      await repo.create(const NewPatient(fullName: 'سارة خالد', fileNo: 'F-20931'), confirmFileNoDuplicate: true);
      expect(adapter.bodies('POST', '/dc/patients'), [
        {'full_name': 'سارة خالد', 'medical_file_no': 'F-20931'},
        {'full_name': 'سارة خالد', 'medical_file_no': 'F-20931', 'confirm_file_no_duplicate': true},
      ]);
    });

    test('the two 409s become PatientConflict with the existing patient id; other errors stay ApiError', () async {
      var answer = 'patient_duplicate';
      final repo = HttpPatientRepository(
        client({
          'POST /dc/patients': (_) => FakeAdapter.status(answer == 'validation_failed' ? 422 : 409, {
            'error': {
              'code': answer,
              'message': 'x',
              'details': {'patient_id': 'p-existing'},
            },
          }),
        }),
      );
      const p = NewPatient(fullName: 'سارة خالد', nationalId: '1012345678', fileNo: 'F-1');

      await expectLater(
        repo.create(p),
        throwsA(
          isA<PatientConflict>()
              .having((e) => e.code, 'code', PatientConflict.duplicate)
              .having((e) => e.patientId, 'id', 'p-existing')
              .having((e) => e.isNationalId, 'national', true),
        ),
      );
      answer = 'patient_file_no_exists';
      await expectLater(
        repo.create(p),
        throwsA(isA<PatientConflict>().having((e) => e.code, 'code', PatientConflict.fileNoExists).having((e) => e.isNationalId, 'national', false)),
      );
      answer = 'validation_failed';
      await expectLater(repo.create(p), throwsA(isA<ApiError>().having((e) => e.status, 'status', 422)));
    });
  });

  group('library', () {
    test('specialties are ordered by ordinal', () async {
      final repo = HttpLibraryRepository(
        client({
          'GET /dc/specialties': (_) => {
            'data': [
              {'id': 's2', 'code': 'ENDO', 'name_ar': 'علاج الجذور', 'name_en': 'Endodontics', 'ordinal': 2},
              {'id': 's1', 'code': 'GEN', 'name_ar': 'طب الأسنان العام', 'name_en': 'General Dentistry', 'ordinal': 1},
            ],
          },
        }),
      );
      final list = await repo.specialties();
      expect(list.map((s) => s.id), ['s1', 's2']);
      expect(list.first.name('en'), 'General Dentistry');
      expect(list.first.name('ar'), 'طب الأسنان العام');
    });

    test('procedures send specialty_id and map the defaults and template id', () async {
      final repo = HttpLibraryRepository(
        client({
          'GET /dc/procedures': (_) => {
            'data': [
              {
                'id': 'pr1',
                'specialty_id': 's2',
                'code': 'ENDO-RCT',
                'name_ar': 'علاج العصب',
                'name_en': 'Root canal treatment',
                'local_anaesthesia_default': true,
                'radiography_default': false,
                'template_id': 't1',
              },
            ],
          },
        }),
      );
      final p = (await repo.procedures('s2')).single;
      expect(adapter.sent.single.uri.queryParameters, {'specialty_id': 's2'});
      expect(
        p,
        const Procedure(
          id: 'pr1',
          specialtyId: 's2',
          code: 'ENDO-RCT',
          nameAr: 'علاج العصب',
          nameEn: 'Root canal treatment',
          localAnaesthesiaDefault: true,
          templateId: 't1',
        ),
      );
    });

    test('templates send only the given filters and map the summary', () async {
      final repo = HttpLibraryRepository(
        client({
          'GET /dc/templates': (_) => {
            'data': [
              {
                'id': 't1',
                'code': 'ENDO-RCT',
                'kind': 'procedure',
                'specialty_id': 's2',
                'procedure_id': 'pr1',
                'title_ar': 'إقرار علاج العصب',
                'title_en': 'Root canal treatment consent',
                'current_version_no': 3,
                'is_draft': true,
              },
            ],
            'meta': {'next_cursor': null},
          },
        }),
      );
      final t = (await repo.templates(specialtyId: 's2')).single;
      expect(adapter.sent.last.uri.queryParameters, {'specialty_id': 's2'});
      expect(t.currentVersionNo, 3);
      expect(t.isDraft, isTrue);
      expect(t.title('en'), 'Root canal treatment consent');
      await repo.templates(kind: 'general', q: '  ');
      expect(adapter.sent.last.uri.queryParameters, {'kind': 'general'});
    });

    test('a template maps its version and sections, sorted, with condition and edit policy', () async {
      Map<String, Object?> section(String id, int ordinal, String type, String condition, String policy, {String? dedupe, bool flags = false}) => {
        'id': id,
        'ordinal': ordinal,
        'section_type': type,
        'condition': condition,
        'dedupe_key': dedupe,
        'body_ar': 'نص',
        'body_en': 'text',
        'edit_policy': policy,
        'mandatory': flags,
        'review_on_change': flags,
      };
      final repo = HttpLibraryRepository(
        client({
          'GET /dc/templates/t1': (_) => {
            'data': {
              'id': 't1',
              'code': 'ENDO-RCT',
              'kind': 'procedure',
              'specialty_id': 's2',
              'procedure_id': 'pr1',
              'title_ar': 'إقرار علاج العصب',
              'title_en': 'Root canal treatment consent',
              'current_version_no': 2,
              'is_draft': false,
              'version': {
                'id': 'v2',
                'version_no': 2,
                'status': 'published',
                'layout': 'standard',
                'approved_on': '2026-12-01',
                'sections': [
                  section('sec2', 2, 'la_notes', 'local_anaesthesia', 'addition_only', flags: true),
                  section('sec1', 1, 'risks', 'always', 'locked', dedupe: 'general.ack'),
                  section('sec3', 3, 'radiography_notes', 'radiography', 'something_new'),
                ],
              },
            },
          },
        }),
      );
      final d = await repo.template('t1');
      expect(d.summary.code, 'ENDO-RCT');
      expect(d.version.versionNo, 2);
      expect(d.version.approvedOn, '2026-12-01');
      expect(d.version.sections.map((s) => s.id), ['sec1', 'sec2', 'sec3']);
      expect(d.version.sections[0].dedupeKey, 'general.ack');
      expect(d.version.sections[0].editPolicy, EditPolicy.locked);
      expect(d.version.sections[1].condition, SectionCondition.localAnaesthesia);
      expect(d.version.sections[1].editPolicy, EditPolicy.additionOnly);
      expect(d.version.sections[1].mandatory && d.version.sections[1].reviewOnChange, isTrue);
      expect(d.version.sections[2].condition, SectionCondition.radiography);
      expect(d.version.sections[2].editPolicy, EditPolicy.other);
    });
  });
}
