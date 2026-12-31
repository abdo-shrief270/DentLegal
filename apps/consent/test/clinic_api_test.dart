import 'dart:typed_data';

import 'package:dental_consent/features/auth/domain/auth_models.dart';
import 'package:dental_consent/features/clinics/data/dc_api.dart';
import 'package:dental_consent/features/clinics/data/http_clinic_repository.dart';
import 'package:dental_consent/features/clinics/domain/clinic_models.dart';
import 'package:dental_consent/features/clinics/presentation/clinic_providers.dart';
import 'package:dental_consent/features/clinics/presentation/clinic_ui.dart';
import 'package:dental_consent/features/library/data/http_library_repository.dart';
import 'package:dental_consent/features/patients/data/http_patient_repository.dart';
import 'package:dental_consent/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:dental_consent/features/staff/data/http_staff_activation_repository.dart';
import 'package:dio/dio.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/api/api_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderContainer;
import 'package:dl_core/api/token_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_adapter.dart';

/// The clinic, member, grant, branding and activation calls against docs/dental-consent-api.md §1–3, and the scope
/// headers. Synthetic data only.
void main() {
  late MemoryTokenStore tokens;
  late FakeAdapter adapter;

  ApiClient client(Map<String, Object Function(RequestOptions r)> routes) {
    adapter = FakeAdapter(routes);
    return ApiClient(tokens: tokens, baseUrl: 'http://api.test')..dio.httpClientAdapter = adapter;
  }

  setUp(() async {
    tokens = MemoryTokenStore();
    await tokens.write('tok');
  });

  final clinicJson = {
    'id': 'c-1',
    'name_ar': 'عيادة الاختبار',
    'name_en': 'Test Clinic',
    'city': 'جدة',
    'address': null,
    'phone': '+966500000000',
    'licence_no': null,
    'status': 'active',
    'is_demo': true,
    'logo_max_height_mm': 22,
    'active_logo': {'id': 'l-1', 'url': 'https://files.test/l-1.png', 'width_px': 800, 'height_px': 240},
    'my_role': 'admin',
    'created_at': '2026-12-01T10:00:00Z',
  };
  final memberJson = {
    'id': 'm-9',
    'user': {'id': 'u-9', 'name': 'موظف تجريبي', 'phone_last4': '0009', 'email': null},
    'role': 'staff',
    'status': 'pending',
    'invited_by': 'u-1',
    'created_at': '2026-12-01T10:00:00Z',
  };

  group('scope headers', () {
    const dentist = ScopeHeaders(clinicId: 'c-1');
    const staff = ScopeHeaders(clinicId: 'c-1', doctorId: 'u-doc');

    Future<Map<String, dynamic>> headersFor(ScopeHeaders? scope, String path) async {
      final api = client({
        'GET $path': (_) => {'data': <String, dynamic>{}},
      })..installClinicScope(() => scope);
      await api.get<Object?>(path);
      return adapter.sent.last.headers;
    }

    test('a doctor sends X-Clinic-Id only; an employee also X-Doctor-Id', () async {
      final d = await headersFor(dentist, '/dc/patients');
      expect(d['X-Clinic-Id'], 'c-1');
      expect(d.containsKey('X-Doctor-Id'), isFalse);

      final s = await headersFor(staff, '/dc/patients');
      expect(s['X-Clinic-Id'], 'c-1');
      expect(s['X-Doctor-Id'], 'u-doc');
    });

    test('the patients and library repositories, built on dcApiClientProvider, send the chosen clinic and doctor', () async {
      adapter = FakeAdapter({
        'GET /dc/patients/search': (_) => {
          'data': <Object?>[],
          'meta': <String, Object?>{'next_cursor': null},
        },
        'GET /dc/templates': (_) => {
          'data': <Object?>[],
          'meta': <String, Object?>{'next_cursor': null},
        },
      });
      final api = ApiClient(tokens: tokens, baseUrl: 'http://api.test')..dio.httpClientAdapter = adapter;
      final c = ProviderContainer(overrides: [apiClientProvider.overrideWithValue(api)]);
      addTearDown(c.dispose);
      // What clinicScopeProvider writes once a clinic (and, for an employee, a doctor) is chosen.
      c.read(currentScopeHeadersProvider).value = staff;

      await HttpPatientRepository(c.read(dcApiClientProvider)).search('سارة');
      final search = adapter.sent.last;
      expect(search.uri.path, '/api/v1/dc/patients/search');
      expect(search.headers['X-Clinic-Id'], 'c-1');
      expect(search.headers['X-Doctor-Id'], 'u-doc');

      await HttpLibraryRepository(c.read(dcApiClientProvider)).templates();
      expect(adapter.sent.last.headers['X-Clinic-Id'], 'c-1');

      c.read(currentScopeHeadersProvider).value = dentist;
      await HttpPatientRepository(c.read(dcApiClientProvider)).search('سارة');
      expect(adapter.sent.last.headers['X-Clinic-Id'], 'c-1');
      expect(adapter.sent.last.headers.containsKey('X-Doctor-Id'), isFalse);
    });

    test('not on the context, the entitlement check, activation or non-/dc routes, nor before a clinic is chosen', () async {
      for (final path in ['/dc/me/context', '/dc/me', '/dc/auth/logout', '/dc/entitlement', '/me']) {
        final h = await headersFor(staff, path);
        expect(h.containsKey('X-Clinic-Id'), isFalse, reason: path);
        expect(h.containsKey('X-Doctor-Id'), isFalse, reason: path);
      }
      expect((await headersFor(null, '/dc/patients')).containsKey('X-Clinic-Id'), isFalse);
      expect(ClinicScopeInterceptor.appliesTo('/dc/staff/activate'), isFalse);
      expect(ClinicScopeInterceptor.appliesTo('/dc/clinics/c-1/members?cursor=x'), isTrue);
    });

    test('ClinicScope gives the headers by role', () {
      const access = ClinicAccess(
        clinic: Clinic(id: 'c-1', nameAr: 'ع'),
        doctors: [ContextDoctor(id: 'u-doc', name: 'د')],
      );
      expect(ClinicScope(access: access, doctor: access.doctors.single, isStaff: false).headers?.doctorId, isNull);
      expect(ClinicScope(access: access, doctor: access.doctors.single, isStaff: true).headers?.doctorId, 'u-doc');
    });

    test('a dentist whose membership is admin-only (no doctors in the context) manages the clinic without scope headers', () {
      const access = ClinicAccess(
        clinic: Clinic(id: 'c-1', nameAr: 'ع', myRole: ClinicRole.admin),
      );
      const ctx = ClinicContext(isStaff: false, clinics: [access]);
      final scope = resolveScope(ctx, (clinicId: 'c-1', doctorId: null));
      expect(scope, isNotNull);
      expect(scope!.canWork, isFalse);
      expect(scope.headers, isNull, reason: 'X-Clinic-Id for an admin-only clinic is refused with clinic_membership_required');
      expect(resolveScope(const ClinicContext(isStaff: true, clinics: [access]), (clinicId: 'c-1', doctorId: null)), isNull);
    });
  });

  group('HttpClinicRepository', () {
    test('GET /dc/me/context maps the role, clinics and doctors with their permissions', () async {
      final repo = HttpClinicRepository(
        client({
          'GET /dc/me/context': (_) => {
            'data': {
              'role': 'clinic_staff',
              'clinics': [
                {
                  'clinic': clinicJson,
                  'doctors': [
                    {
                      'id': 'u-doc',
                      'name': 'د. تجريبي',
                      'permissions': ['consents.view', 'patients.manage', 'unknown.permission'],
                    },
                  ],
                },
              ],
            },
          },
        }),
      );
      final ctx = await repo.context();
      expect(ctx.isStaff, isTrue);
      final clinic = ctx.clinics.single.clinic;
      expect(clinic.nameEn, 'Test Clinic');
      expect(clinic.myRole, ClinicRole.admin);
      expect(clinic.logoMaxHeightMm, 22);
      expect(clinic.activeLogo?.aspectRatio, closeTo(800 / 240, 1e-9));
      expect(ctx.clinics.single.doctors.single.permissions, {StaffPermission.consentsView, StaffPermission.patientsManage});
      expect(adapter.sent.single.headers['Authorization'], 'Bearer tok');
    });

    test('create (POST) and edit (PATCH) send the contract body', () async {
      final repo = HttpClinicRepository(
        client({
          'POST /dc/clinics': (_) => FakeAdapter.status(201, {'data': clinicJson}),
          'PATCH /dc/clinics/c-1': (_) => {'data': clinicJson},
        }),
      );
      const draft = ClinicDraft(nameAr: ' عيادة الاختبار ', nameEn: '', city: 'جدة', phone: '+966500000000');
      expect((await repo.createClinic(draft)).id, 'c-1');
      expect(adapter.bodies('POST', '/dc/clinics').single, {
        'name_ar': 'عيادة الاختبار',
        'name_en': null,
        'city': 'جدة',
        'address': null,
        'phone': '+966500000000',
        'licence_no': null,
      });
      await repo.updateClinic('c-1', draft);
      expect(adapter.count('PATCH', '/dc/clinics/c-1'), 1);
      expect(adapter.sent.last.headers.containsKey(DcRequestInterceptor.methodHeader), isFalse);
    });

    test('members: list, add a doctor, invite an employee (code once), re-issue, change and remove', () async {
      final repo = HttpClinicRepository(
        client({
          'GET /dc/clinics/c-1/members': (_) => {
            'data': [memberJson],
          },
          // MemberController@store for an employee: the code and its expiry sit next to `data`.
          'POST /dc/clinics/c-1/members': (r) => (r.data as Map)['role'] == 'staff'
              ? FakeAdapter.status(201, {'data': memberJson, 'access_code': 'ABCD-2345', 'access_code_expires_at': '2026-12-04T10:00:00Z'})
              : FakeAdapter.status(201, {
                  'data': {...memberJson, 'role': 'doctor', 'status': 'active'},
                }),
          'POST /dc/clinics/c-1/members/m-9/access-code': (_) => {
            'data': {'access_code': 'WXYZ-6789', 'expires_at': '2026-12-04T10:00:00Z'},
          },
          'PATCH /dc/clinics/c-1/members/m-9': (_) => {
            'data': {...memberJson, 'status': 'suspended'},
          },
          'DELETE /dc/clinics/c-1/members/m-1': (_) => FakeAdapter.status(409, {
            'error': {'code': 'last_owner', 'message': 'x'},
          }),
        }),
      );

      final list = await repo.members('c-1');
      expect(list.single.name, 'موظف تجريبي');
      expect(list.single.status, MemberStatus.pending);
      expect(list.single.phoneLast4, '0009');

      final doctor = await repo.addDoctor('c-1', login: ' doctor@example.com ', role: ClinicRole.admin);
      expect(doctor.role, ClinicRole.doctor);
      expect(adapter.bodies('POST', '/members').last, {'role': 'admin', 'login': 'doctor@example.com'});

      final invite = await repo.inviteStaff('c-1', name: 'موظف تجريبي', phone: '0500000009');
      expect(invite.code.code, 'ABCD-2345');
      expect(invite.code.expiresAt, DateTime.utc(2026, 12, 4, 10));
      expect(invite.member.id, 'm-9');
      expect(adapter.bodies('POST', '/members').last, {'role': 'staff', 'name': 'موظف تجريبي', 'phone': '0500000009'});

      final code = await repo.reissueAccessCode('c-1', 'm-9');
      expect(code.code, 'WXYZ-6789');
      expect(code.expiresAt, DateTime.utc(2026, 12, 4, 10));

      expect((await repo.updateMember('c-1', 'm-9', status: MemberStatus.suspended)).status, MemberStatus.suspended);
      expect(adapter.bodies('PATCH', '/members/m-9').single, {'status': 'suspended'});

      await expectLater(repo.removeMember('c-1', 'm-1'), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'last_owner')));
    });

    test('add-doctor and invite refusals: validation_failed with text messages per field', () async {
      // ErrorRenderer + ClinicMembers: `details.fields.<field>` holds messages, not rule codes.
      Object refuse(String field, String message) => FakeAdapter.status(422, {
        'error': {
          'code': 'validation_failed',
          'message': 'تحقق من البيانات المدخلة.',
          'details': {
            'fields': {
              field: [message],
            },
          },
        },
        'errors': {
          field: [message],
        },
      });
      final repo = HttpClinicRepository(
        client({
          'POST /dc/clinics/c-1/members': (r) => switch ((r.data as Map)['login'] ?? (r.data as Map)['phone']) {
            'unknown@example.com' => refuse('login', 'لا يوجد طبيب فعّال بهذا الرقم أو البريد.'),
            _ => refuse('login', 'هذا الشخص عضو في العيادة بالفعل.'),
          },
        }),
      );
      final l10n = lookupAppLocalizations(const Locale('en'));
      Future<String> text(Future<Object?> call) async {
        try {
          await call;
        } catch (e) {
          return clinicErrorText(l10n, e);
        }
        fail('expected an error');
      }

      expect(await text(repo.addDoctor('c-1', login: 'unknown@example.com')), l10n.clinicMemberLoginNotFound);
      expect(await text(repo.addDoctor('c-1', login: 'member@example.com')), l10n.clinicMemberAlreadyMember);
      await expectLater(
        repo.addDoctor('c-1', login: 'unknown@example.com'),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'validation_failed').having((e) => (e.details['fields'] as Map)['login'], 'login', isNotEmpty)),
      );
    });

    test('every logo_invalid reason and the clinic error codes have their own message', () {
      final l10n = lookupAppLocalizations(const Locale('en'));
      ApiError err(String code, int status, [Map<String, dynamic> details = const {}]) => ApiError(code, 'x', status: status, details: details);
      final reasons = ['unsupported_type', 'too_large', 'too_small', 'dimensions_too_large', 'unreadable', 'svg_unsafe', 'svg_no_size', 'svg_unavailable'];
      final texts = {
        for (final r in reasons) clinicErrorText(l10n, err('logo_invalid', 422, {'reason': r})),
      };
      expect(texts, hasLength(reasons.length));
      expect(clinicErrorText(l10n, err('not_found', 404)), l10n.clinicErrorNotFound);
      expect(clinicErrorText(l10n, err('clinic_role_required', 403)), l10n.clinicErrorRoleRequired);
      expect(clinicErrorText(l10n, err('last_owner', 409)), l10n.clinicErrorLastOwner);
      Map<String, dynamic> field(String f, String m) => {
        'fields': {
          f: [m],
        },
      };
      expect(
        clinicErrorText(l10n, err('validation_failed', 422, field('phone', 'هذا الرقم مسجّل بحساب آخر في المنصة؛ أضفه كطبيب أو استخدم رقمًا آخر.'))),
        l10n.clinicMemberPhoneTaken,
      );
      expect(clinicErrorText(l10n, err('validation_failed', 422, field('phone', 'رقم الجوال غير صحيح.'))), l10n.clinicMemberPhoneInvalid);
      expect(clinicErrorText(l10n, err('validation_failed', 422, field('phone', 'هذا الشخص عضو في العيادة بالفعل.'))), l10n.clinicMemberAlreadyMember);
    });

    test('grants: list, PUT with the codes, empty permissions revoke (204)', () async {
      final repo = HttpClinicRepository(
        client({
          'GET /dc/clinics/c-1/grants': (_) => {
            'data': [
              {
                'id': 'g-1',
                'doctor_user_id': 'u-doc',
                'staff_user_id': 'u-9',
                'permissions': ['consents.prepare'],
                'granted_by': 'u-doc',
                'created_at': '2026-12-01T10:00:00Z',
              },
            ],
          },
          'PUT /dc/clinics/c-1/grants': (r) => ((r.data as Map)['permissions'] as List).isEmpty
              ? FakeAdapter.status(204, null)
              // GrantController@put: 200 with the grant whether it was created or replaced.
              : {
                  'data': {
                    'id': 'g-2',
                    'doctor_user_id': 'u-doc',
                    'staff_user_id': 'u-9',
                    'permissions': (r.data as Map)['permissions'],
                    'granted_by': 'u-doc',
                    'created_at': '2026-12-01T10:00:00Z',
                  },
                },
        }),
      );
      expect((await repo.grants('c-1')).single.permissions, {StaffPermission.consentsPrepare});

      final g = await repo.putGrant(
        'c-1',
        doctorUserId: 'u-doc',
        staffUserId: 'u-9',
        permissions: {StaffPermission.consentsDownload, StaffPermission.patientsManage},
      );
      expect(g?.permissions, {StaffPermission.consentsDownload, StaffPermission.patientsManage});
      expect(adapter.bodies('PUT', '/grants').last, {
        'doctor_user_id': 'u-doc',
        'staff_user_id': 'u-9',
        'permissions': ['patients.manage', 'consents.download'],
      });

      expect(await repo.putGrant('c-1', doctorUserId: 'u-doc', staffUserId: 'u-9', permissions: {}), isNull);
    });

    test('branding: get, multipart upload with activate, PATCH the height and active logo', () async {
      final brandingJson = {
        'logos': [
          {'id': 'l-1', 'url': 'https://files.test/l-1.png', 'width_px': 1200, 'height_px': 360, 'original_mime': 'image/svg+xml', 'created_at': null},
        ],
        'active_logo_id': 'l-1',
        'logo_max_height_mm': 40,
      };
      final repo = HttpClinicRepository(
        client({
          'GET /dc/clinics/c-1/branding': (_) => {'data': brandingJson},
          'POST /dc/clinics/c-1/branding/logo': (_) => FakeAdapter.status(201, {'data': (brandingJson['logos'] as List).first}),
          'PATCH /dc/clinics/c-1/branding': (_) => {'data': brandingJson},
        }),
      );
      final b = await repo.branding('c-1');
      expect(b.activeLogo?.originalMime, 'image/svg+xml');
      expect(b.logoMaxHeightMm, LogoHeight.max, reason: 'out-of-range values are clamped to 12–30');

      await repo.uploadLogo('c-1', bytes: Uint8List.fromList([1, 2, 3]), filename: 'logo.webp', activate: true);
      final form = adapter.sent.last.data as FormData;
      expect(form.files.single.key, 'file');
      expect(form.files.single.value.filename, 'logo.webp');
      expect(form.files.single.value.contentType.toString(), 'image/webp');
      expect({for (final f in form.fields) f.key: f.value}, {'activate': '1'});

      await repo.updateBranding('c-1', logoMaxHeightMm: 24);
      await repo.updateBranding('c-1', activeLogoId: 'l-1');
      expect(adapter.bodies('PATCH', '/branding'), [
        {'logo_max_height_mm': 24},
        {'active_logo_id': 'l-1'},
      ]);
    });

    test('a logo refusal keeps its reason', () async {
      final repo = HttpClinicRepository(
        client({
          'POST /dc/clinics/c-1/branding/logo': (_) => FakeAdapter.status(422, {
            'error': {
              'code': 'logo_invalid',
              'message': 'x',
              'details': {'reason': 'too_small'},
            },
          }),
        }),
      );
      await expectLater(
        repo.uploadLogo('c-1', bytes: Uint8List(4), filename: 'a.png'),
        throwsA(isA<ApiError>().having((e) => e.details['reason'], 'reason', 'too_small')),
      );
    });
  });

  group('HttpStaffActivationRepository', () {
    test('POST /dc/staff/activate stores the clinic_staff token and returns an employee session', () async {
      await tokens.clear();
      final repo = HttpStaffActivationRepository(
        client({
          'POST /dc/staff/activate': (r) => (r.data as Map)['access_code'] == 'RZ7K-4MPQ'
              ? {
                  // PasswordAuthController::session, as /auth/login.
                  'data': {
                    'token': 'staff-tok',
                    'needs_profile': false,
                    'user': {
                      'id': 'u-9',
                      'name': 'موظفة تجريبية',
                      'phone': '+966500000009',
                      'role': 'clinic_staff',
                      'needs_profile': false,
                      'profile': null,
                      'consents': {
                        'terms': {'granted': false, 'current_version': '1'},
                      },
                    },
                  },
                }
              : FakeAdapter.status(422, {
                  'error': {'code': 'access_code_invalid', 'message': 'x'},
                }),
        }),
        tokens,
        platform: 'web',
      );

      final session = await repo.activate(phone: ' 0500000009 ', accessCode: 'rz7k 4mpq', password: 'Staff-pass-1');
      expect(session.role, SessionRole.clinicStaff);
      expect(session.needsProfile, isFalse);
      expect(session.displayName, 'موظفة تجريبية');
      expect(session.phone, '500000009');
      expect(await tokens.read(), 'staff-tok');
      final body = adapter.bodies('POST', '/dc/staff/activate').single as Map;
      expect(body['phone'], '0500000009');
      expect(body['access_code'], 'RZ7K-4MPQ');
      expect(body['password'], 'Staff-pass-1');
      expect(body['password_confirmation'], 'Staff-pass-1');
      expect(body['device'], {'platform': 'web', 'app_version': isNotEmpty});
      expect(adapter.sent.single.headers.containsKey('X-Clinic-Id'), isFalse);

      await expectLater(
        repo.activate(phone: '0500000009', accessCode: 'XXXX-0000', password: 'Staff-pass-1'),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'access_code_invalid')),
      );
    });
  });
}
