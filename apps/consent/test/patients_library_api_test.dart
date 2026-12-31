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

/// The patient and library HTTP repositories against the JSON the back end actually returns (PatientResource,
/// PatientController, LibraryPresenter, ErrorRenderer; examples follow apps/api/tests/Feature/Consent). Synthetic data.
void main() {
  late FakeAdapter adapter;

  ApiClient client(Map<String, Object Function(RequestOptions r)> routes) {
    adapter = FakeAdapter(routes);
    final api = ApiClient(tokens: MemoryTokenStore(), baseUrl: 'http://api.test');
    api.dio.httpClientAdapter = adapter;
    return api;
  }

  // PatientResource: national ID first and only as last4; the file number normalised (no dashes, upper case).
  Map<String, Object?> patientJson(String id, {String? last4 = '0017', String? fileNo = 'F20931', int consents = 2}) => {
    'id': id,
    'full_name': 'سارة خالد التجريبية',
    'identifiers': [
      if (last4 != null) {'type': 'national_id', 'last4': last4},
      if (fileNo != null) {'type': 'medical_file_no', 'value': fileNo},
    ],
    'consents_count': consents,
    'created_at': '2026-12-01T09:30:00Z',
  };

  // A Laravel resource collection from cursorPaginate.
  Map<String, Object?> cursorPage(List<Object?> data, {String? next}) => {
    'data': data,
    'links': {'first': null, 'last': null, 'prev': null, 'next': next == null ? null : 'http://api.test/api/v1/dc/patients/search?cursor=$next'},
    'meta': {'path': 'http://api.test/api/v1/dc/patients/search', 'per_page': 20, 'next_cursor': next, 'prev_cursor': null},
  };

  Map<String, Object?> apiError(String code, {Map<String, Object?> details = const {}}) => {
    'error': {'code': code, 'message': 'رسالة', 'details': details},
  };

  const id1 = '0193f6a2-7c1e-7000-8000-000000000001';
  const id2 = '0193f6a2-7c1e-7000-8000-000000000002';
  const id3 = '0193f6a2-7c1e-7000-8000-000000000003';

  group('patients', () {
    test('search sends q and maps the identifiers: national ID as last 4 only, the file number in full', () async {
      final repo = HttpPatientRepository(
        client({
          'GET /dc/patients/search': (r) => cursorPage([patientJson(id1), patientJson(id2, last4: null, fileNo: null, consents: 0)], next: 'eyJjIjoxfQ'),
        }),
      );

      final list = await repo.search('1000000017');
      expect(adapter.sent.single.uri.queryParameters, {'q': '1000000017'});
      expect(adapter.sent.single.uri.path, '/api/v1/dc/patients/search');
      expect(
        list.first,
        Patient(
          id: id1,
          fullName: 'سارة خالد التجريبية',
          nationalIdLast4: '0017',
          fileNo: 'F20931',
          consentsCount: 2,
          createdAt: DateTime.utc(2026, 12, 1, 9, 30),
        ),
      );
      expect(list.first.maskedNationalId, '•••• 0017');
      expect(list.last.maskedNationalId, isNull);
      expect(list.last.fileNo, isNull);
      expect(list.last.consentsCount, 0);
    });

    test('an identifier type the app does not know is ignored', () async {
      final json = patientJson(id1)
        ..['identifiers'] = [
          {'type': 'passport', 'value': 'X1'},
          {'type': 'medical_file_no', 'value': 'F1'},
        ];
      final p = Patient.fromJson(json);
      expect(p.fileNo, 'F1');
      expect(p.nationalIdLast4, isNull);
    });

    test('search without clinic membership is a 403 ApiError the screens can name', () async {
      final repo = HttpPatientRepository(client({'GET /dc/patients/search': (_) => FakeAdapter.status(403, apiError('clinic_membership_required'))}));
      await expectLater(
        repo.search('test'),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'clinic_membership_required').having((e) => e.status, 'status', 403)),
      );
    });

    test('get reads one patient', () async {
      final repo = HttpPatientRepository(
        client({
          'GET /dc/patients/$id3': (_) => {'data': patientJson(id3)},
        }),
      );
      expect((await repo.get(id3)).id, id3);
    });

    test('match sends only the filled fields and maps the three outcomes', () async {
      final repo = HttpPatientRepository(
        client({
          'POST /dc/patients/match': (_) => {
            'data': {
              'national_id_match': patientJson(id1),
              'file_no_match': null,
              'name_matches': [patientJson(id2), patientJson(id3, last4: null)],
            },
          },
        }),
      );

      final m = await repo.match(const NewPatient(fullName: 'سارة خالد', nationalId: '1000000017'));
      expect(adapter.bodies('POST', '/dc/patients/match').single, {'full_name': 'سارة خالد', 'national_id': '1000000017'});
      expect(m.nationalIdMatch?.id, id1);
      expect(m.fileNoMatch, isNull);
      expect(m.nameMatches.map((p) => p.id), [id2, id3]);
      expect(m.isEmpty, isFalse);
      expect(PatientMatch.fromJson(const {'national_id_match': null, 'file_no_match': null, 'name_matches': []}).isEmpty, isTrue);
    });

    test('create posts the fields and confirm_file_no_duplicate only when confirming', () async {
      final repo = HttpPatientRepository(
        client({
          'POST /dc/patients': (_) => FakeAdapter.status(201, {'data': patientJson(id1, last4: null, consents: 0)}),
        }),
      );

      // Sent as typed; the server answers with the normalised value.
      final created = await repo.create(const NewPatient(fullName: 'سارة خالد', fileNo: 'F-20931'));
      expect(created.id, id1);
      expect(created.fileNo, 'F20931');
      await repo.create(const NewPatient(fullName: 'سارة خالد', fileNo: 'F-20931'), confirmFileNoDuplicate: true);
      expect(adapter.bodies('POST', '/dc/patients'), [
        {'full_name': 'سارة خالد', 'medical_file_no': 'F-20931'},
        {'full_name': 'سارة خالد', 'medical_file_no': 'F-20931', 'confirm_file_no_duplicate': true},
      ]);
    });

    test('CR-1: mobile, mobile_owner, age and id_document_checked are sent; the answer carries mobile_last4, owner, age', () async {
      final repo = HttpPatientRepository(
        client({
          'POST /dc/patients/match': (_) => {
            'data': {
              'national_id_match': null,
              'file_no_match': null,
              'mobile_matches': [
                {...patientJson(id2), 'mobile_last4': '0123', 'mobile_owner': 'patient', 'age': 40},
              ],
              'name_matches': [],
            },
          },
          'POST /dc/patients': (_) => FakeAdapter.status(201, {
            'data': {...patientJson(id1), 'mobile_last4': '0123', 'mobile_owner': 'guardian', 'age': 9},
          }),
          'GET /dc/patients/$id1': (_) => {
            'data': {...patientJson(id1), 'mobile_last4': '0123', 'mobile_masked': '05• ••• 0123', 'mobile_owner': 'guardian', 'age': null},
          },
        }),
      );
      const p = NewPatient(
        fullName: 'ريم التجريبية',
        nationalId: '1000000017',
        mobile: '+966500000123',
        mobileOwner: MobileOwner.guardian,
        age: 9,
        idDocumentChecked: true,
      );
      final m = await repo.match(p);
      expect(m.mobileMatches.single.id, id2, reason: 'mobile_matches: the number may be shared');
      expect(m.mobileMatches.single.maskedMobile, '05• ••• 0123');
      expect(m.isEmpty, isFalse);
      final created = await repo.create(p);
      final body = {'full_name': 'ريم التجريبية', 'national_id': '1000000017', 'mobile': '+966500000123', 'mobile_owner': 'guardian', 'age': 9};
      expect(adapter.bodies('POST', '/dc/patients/match').single, body, reason: 'id_document_checked goes with create only');
      expect(adapter.bodies('POST', '/dc/patients').single, {...body, 'id_document_checked': true});
      expect(created.maskedMobile, '05• ••• 0123');
      expect(created.mobileOwner, MobileOwner.guardian);
      expect(created.age, 9);
      expect(created.isMinor, isTrue);

      final detail = await repo.get(id1);
      expect(detail.maskedMobile, '05• ••• 0123');
      expect(detail.age, isNull, reason: 'unknown age stays null, never computed');
      expect(Patient.fromJson({'id': 'x', 'full_name': 'y'}).maskedMobile, isNull, reason: 'older rows without a mobile stay readable');
    });

    test('sex («الجنس»): sent on create only when chosen, read back from the answer', () async {
      final repo = HttpPatientRepository(
        client({
          'POST /dc/patients': (_) => FakeAdapter.status(201, {
            'data': {...patientJson(id1), 'sex': 'female'},
          }),
        }),
      );
      final created = await repo.create(const NewPatient(fullName: 'ريم التجريبية', sex: PatientSex.female));
      await repo.create(const NewPatient(fullName: 'ريم التجريبية'));
      expect(adapter.bodies('POST', '/dc/patients'), [
        {'full_name': 'ريم التجريبية', 'sex': 'female'},
        {'full_name': 'ريم التجريبية'},
      ]);
      expect(created.sex, PatientSex.female);
      expect(Patient.fromJson({'id': 'x', 'full_name': 'y', 'sex': 'male'}).sex, PatientSex.male);
      expect(Patient.fromJson({'id': 'x', 'full_name': 'y', 'sex': null}).sex, isNull);
      expect(Patient.fromJson({'id': 'x', 'full_name': 'y', 'sex': 'other'}).sex, isNull);
    });

    test('the two 409s become PatientConflict with the existing patient id; other errors stay ApiError', () async {
      var answer = 'patient_duplicate';
      final repo = HttpPatientRepository(
        client({
          'POST /dc/patients': (_) => answer == 'validation_failed'
              ? FakeAdapter.status(422, {
                  ...apiError(
                    'validation_failed',
                    details: {
                      'fields': {
                        'medical_file_no': ['رقم الملف غير صالح.'],
                      },
                    },
                  ),
                  'errors': {
                    'medical_file_no': ['رقم الملف غير صالح.'],
                  },
                })
              : FakeAdapter.status(409, apiError(answer, details: {'patient_id': id2})),
        }),
      );
      const p = NewPatient(fullName: 'سارة خالد', nationalId: '1000000017', fileNo: 'F-1');

      await expectLater(
        repo.create(p),
        throwsA(
          isA<PatientConflict>()
              .having((e) => e.code, 'code', PatientConflict.duplicate)
              .having((e) => e.patientId, 'id', id2)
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
    const sEndo = '0193f6a2-0000-7000-8000-0000000000e1';
    const sGen = '0193f6a2-0000-7000-8000-0000000000e0';
    const prRct = '0193f6a2-0000-7000-8000-0000000000a1';
    const tRct = '0193f6a2-0000-7000-8000-0000000000b1';

    Map<String, Object?> summary({String id = tRct, int? versionNo = 1, bool draft = false, String kind = 'procedure'}) => {
      'id': id,
      'code': 'DEMO-ENDO-RCT',
      'kind': kind,
      'specialty_id': kind == 'procedure' ? sEndo : null,
      'procedure_id': kind == 'procedure' ? prRct : null,
      'title_ar': 'إقرار علاج قناة الجذر (نموذج تجريبي)',
      'title_en': 'Root canal treatment consent (demo template)',
      'current_version_no': versionNo,
      'is_draft': draft,
    };

    test('specialties are ordered by ordinal (lower-case codes, ordinals in tens)', () async {
      final repo = HttpLibraryRepository(
        client({
          'GET /dc/specialties': (_) => {
            'data': [
              {'id': sEndo, 'code': 'endodontics', 'name_ar': 'علاج جذور الأسنان', 'name_en': 'Endodontics', 'ordinal': 20},
              {'id': sGen, 'code': 'general', 'name_ar': 'طب الأسنان العام', 'name_en': 'General Dentistry', 'ordinal': 10},
            ],
          },
        }),
      );
      final list = await repo.specialties();
      expect(list.map((s) => s.id), [sGen, sEndo]);
      expect(list.first.name('en'), 'General Dentistry');
      expect(list.first.name('ar'), 'طب الأسنان العام');
    });

    test('procedures send specialty_id and map the defaults and template id', () async {
      final repo = HttpLibraryRepository(
        client({
          'GET /dc/procedures': (_) => {
            'data': [
              {
                'id': prRct,
                'specialty_id': sEndo,
                'code': 'ENDO-RCT',
                'name_ar': 'علاج قناة الجذر',
                'name_en': 'Root canal treatment',
                'local_anaesthesia_default': true,
                'radiography_default': true,
                'template_id': tRct,
              },
            ],
          },
        }),
      );
      final p = (await repo.procedures(sEndo)).single;
      expect(adapter.sent.single.uri.queryParameters, {'specialty_id': sEndo});
      expect(
        p,
        const Procedure(
          id: prRct,
          specialtyId: sEndo,
          code: 'ENDO-RCT',
          nameAr: 'علاج قناة الجذر',
          nameEn: 'Root canal treatment',
          localAnaesthesiaDefault: true,
          radiographyDefault: true,
          templateId: tRct,
        ),
      );
    });

    test('templates send only the given filters, follow meta.next_cursor, and map the summary', () async {
      final repo = HttpLibraryRepository(
        client({
          'GET /dc/templates': (r) => r.uri.queryParameters['cursor'] == null
              ? {
                  'data': [summary(versionNo: 1, draft: true)],
                  'meta': {'next_cursor': 'eyJjb2RlIjoiREVNTyJ9'},
                }
              : {
                  'data': [summary(id: 't-ga', versionNo: null, kind: 'ga')],
                  'meta': {'next_cursor': null},
                },
        }),
      );
      final list = await repo.templates(specialtyId: sEndo);
      expect(adapter.sent.map((r) => r.uri.queryParameters), [
        {'specialty_id': sEndo},
        {'specialty_id': sEndo, 'cursor': 'eyJjb2RlIjoiREVNTyJ9'},
      ]);
      expect(list.first.currentVersionNo, 1);
      expect(list.first.isDraft, isTrue);
      expect(list.first.title('en'), 'Root canal treatment consent (demo template)');
      expect(list.last.currentVersionNo, isNull);
      expect(list.last.isGa, isTrue);
      await repo.templates(kind: 'general', q: '  ');
      expect(adapter.sent[2].uri.queryParameters, {'kind': 'general'});
    });

    Map<String, Object?> section(String id, int ordinal, String type, String condition, String policy, {String? dedupe, bool flags = false}) => {
      'id': id,
      'ordinal': ordinal,
      'section_type': type,
      'condition': condition,
      'dedupe_key': dedupe,
      'body_ar': 'نص للسن {{tooth}}',
      'body_en': 'Synthetic text for tooth {{tooth}}',
      'edit_policy': policy,
      'mandatory': flags,
      'review_on_change': flags,
    };

    test('a published template maps its version, layout, date and sections, sorted, with the real enum values', () async {
      final repo = HttpLibraryRepository(
        client({
          'GET /dc/templates/$tRct': (_) => {
            'data': {
              ...summary(versionNo: 2),
              'version': {
                'id': 'v2',
                'version_no': 2,
                'status': 'published',
                'layout': 'sequential',
                'approved_on': '2026-12-01',
                'sections': [
                  section('sec2', 20, 'local_anaesthesia', 'local_anaesthesia', 'addition_only', flags: true),
                  section('sec1', 10, 'risks', 'always', 'locked', dedupe: 'risks.general'),
                  section('sec3', 30, 'radiography', 'radiography', 'deletion_restricted'),
                  section('sec4', 40, 'guardian', 'minor', 'editable'),
                  section('sec5', 50, 'something_new', 'something_new', 'something_new'),
                ],
              },
            },
          },
        }),
      );
      final d = await repo.template(tRct);
      expect(d.summary.code, 'DEMO-ENDO-RCT');
      expect(d.version.versionNo, 2);
      expect(d.version.approvedOn, '2026-12-01');
      expect(d.version.isDraft, isFalse);
      expect(d.version.sideBySide, isFalse);
      final s = d.version.sections;
      expect(s.map((s) => s.id), ['sec1', 'sec2', 'sec3', 'sec4', 'sec5']);
      expect(s[0].dedupeKey, 'risks.general');
      expect(s[0].editPolicy, EditPolicy.locked);
      expect(s[1].condition, SectionCondition.localAnaesthesia);
      expect(s[1].editPolicy, EditPolicy.additionOnly);
      expect(s[1].mandatory && s[1].reviewOnChange, isTrue);
      expect(s[2].condition, SectionCondition.radiography);
      expect(s[2].editPolicy, EditPolicy.deletionRestricted);
      expect(s[3].condition, SectionCondition.minor);
      expect(s[3].editPolicy, EditPolicy.editable);
      expect(s[4].condition, SectionCondition.other);
      expect(s[4].editPolicy, EditPolicy.other);
    });

    test('a draft shown to a demo clinic has no approval date and is a draft', () async {
      final repo = HttpLibraryRepository(
        client({
          'GET /dc/templates/$tRct': (_) => {
            'data': {
              ...summary(draft: true),
              'version': {
                'id': 'v1',
                'version_no': 1,
                'status': 'draft',
                'layout': 'side_by_side',
                'approved_on': null,
                'sections': [section('sec1', 10, 'description', 'always', 'addition_only')],
              },
            },
          },
        }),
      );
      final d = await repo.template(tRct);
      expect(d.version.isDraft, isTrue);
      expect(d.version.approvedOn, isNull);
      expect(d.version.sideBySide, isTrue);
    });

    test('a template not published for this clinic is a 409 template_not_published', () async {
      final repo = HttpLibraryRepository(client({'GET /dc/templates/$tRct': (_) => FakeAdapter.status(409, apiError('template_not_published'))}));
      await expectLater(repo.template(tRct), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'template_not_published')));
    });
  });
}
