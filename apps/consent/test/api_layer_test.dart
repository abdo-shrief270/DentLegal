import 'package:dental_consent/features/auth/data/http_auth_repository.dart';
import 'package:dental_consent/features/auth/domain/auth_repository.dart';
import 'package:dental_consent/features/entitlement/data/http_entitlement_repository.dart';
import 'package:dental_consent/features/entitlement/domain/entitlement.dart';
import 'package:dio/dio.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_adapter.dart';

/// The HTTP layer against the API's shapes (apps/api/app/Modules/Identity, plan §5 for `/dc/entitlement`). Synthetic
/// data only.
void main() {
  late MemoryTokenStore tokens;
  late FakeAdapter adapter;

  ApiClient client(Map<String, Object Function(RequestOptions r)> routes) {
    adapter = FakeAdapter(routes);
    final api = ApiClient(tokens: tokens, baseUrl: 'http://api.test');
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
  };

  setUp(() => tokens = MemoryTokenStore());

  group('auth', () {
    test('login sends the same body as DentLegal, stores the token and maps the session; errors become AuthException', () async {
      final repo = HttpAuthRepository(
        client({
          'POST /auth/login': (r) => (r.data as Map)['password'] == 'Dent-pass-2026'
              ? {
                  'data': {'token': 'tok-login', 'needs_profile': false, 'user': me},
                }
              : FakeAdapter.status(422, {
                  'error': {'code': 'invalid_credentials', 'message': 'بيانات الدخول غير صحيحة.'},
                }),
        }),
        tokens,
        platform: 'android',
      );

      final session = await repo.login(' 0551234417 ', 'Dent-pass-2026');
      expect(await tokens.read(), 'tok-login');
      expect(session.phone, '551234417');
      expect(session.profile?.name, 'د. رافع الحميد');
      expect(session.profile?.facility, 'عيادة تجريبية');
      expect(session.profile?.licenseNo, '00-TEST-1');
      final sent = adapter.bodies('POST', '/auth/login').single as Map;
      expect(sent['login'], '0551234417');
      expect(sent['password'], 'Dent-pass-2026');
      expect(sent['device'], {'platform': 'android', 'app_version': isNotEmpty});
      expect(adapter.sent.first.uri.toString(), 'http://api.test/api/v1/auth/login');

      await expectLater(repo.login('0551234417', 'wrong'), throwsA(isA<AuthException>().having((e) => e.code, 'code', AuthException.invalidCredentials)));
    });

    test('an account whose set-up is not finished in DentLegal is refused and its new token revoked', () async {
      final repo = HttpAuthRepository(
        client({
          'POST /auth/login': (_) => {
            'data': {
              'token': 'tok-new',
              'needs_profile': true,
              'user': {...me, 'needs_profile': true, 'profile': null},
            },
          },
          'POST /dc/auth/logout': (_) => {'data': null},
        }),
        tokens,
        platform: 'ios',
      );

      await expectLater(repo.login('551234417', 'Dent-pass-2026'), throwsA(isA<AuthException>().having((e) => e.code, 'code', AuthException.accountNotActive)));
      expect(adapter.count('POST', '/dc/auth/logout'), 1);
      expect(adapter.sent.last.headers['Authorization'], 'Bearer tok-new');
      expect(await tokens.read(), isNull);
    });

    test('an inactive-account error code from the API is the «activate in DentLegal» message', () async {
      final repo = HttpAuthRepository(
        client({
          'POST /auth/login': (_) => FakeAdapter.status(403, {
            'error': {'code': 'account_inactive', 'message': 'الحساب غير مفعّل.'},
          }),
        }),
        tokens,
        platform: 'web',
      );
      await expectLater(repo.login('551234417', 'x'), throwsA(isA<AuthException>().having((e) => e.code, 'code', AuthException.accountNotActive)));
    });

    test('sessionFromMe mirrors the DentLegal mapping', () {
      final s = HttpAuthRepository.sessionFromMe(me);
      expect(s.phone, '551234417');
      expect(s.profile?.specialty, 'زراعة الأسنان');
      expect(s.profile?.city, 'جدة');
      expect(HttpAuthRepository.sessionFromMe({...me, 'needs_profile': true}).profile, isNull);
      expect(HttpAuthRepository.sessionFromMe({...me, 'needs_profile': null, 'profile': null}).needsProfile, isTrue);
    });

    test('restore: no token → null; a working token → GET /dc/me; a revoked one is dropped', () async {
      var status = 200;
      final repo = HttpAuthRepository(
        client({
          'GET /dc/me': (_) => status == 200
              ? {'data': me}
              : FakeAdapter.status(status, {
                  'error': {'code': 'unauthenticated', 'message': 'x'},
                }),
        }),
        tokens,
        platform: 'android',
      );

      expect(await repo.restore(), isNull);
      expect(adapter.sent, isEmpty);

      await tokens.write('tok');
      expect((await repo.restore())?.profile?.name, 'د. رافع الحميد');
      expect(adapter.sent.single.headers['Authorization'], 'Bearer tok');

      status = 401;
      expect(await repo.restore(), isNull);
      expect(await tokens.read(), isNull);
    });

    test('an employee (clinic_staff) restores through GET /dc/me and signs out through POST /dc/auth/logout', () async {
      await tokens.write('staff-tok');
      final repo = HttpAuthRepository(
        client({
          'GET /dc/me': (_) => {
            'data': {
              'id': 'u-9',
              'name': 'موظفة تجريبية',
              'phone': '+966500000009',
              'role': 'clinic_staff',
              'needs_profile': false,
              'profile': null,
              'consents': <String, Object?>{},
            },
          },
          'POST /dc/auth/logout': (_) => FakeAdapter.status(204, null),
        }),
        tokens,
        platform: 'web',
      );
      final s = await repo.restore();
      expect(s?.isStaff, isTrue);
      expect(s?.needsProfile, isFalse);
      expect(s?.displayName, 'موظفة تجريبية');
      await repo.logout();
      expect(adapter.count('POST', '/dc/auth/logout'), 1);
      expect(adapter.sent.map((r) => r.uri.path), isNot(contains('/api/v1/auth/logout')));
      expect(await tokens.read(), isNull);
    });

    test('logout posts /dc/auth/logout and clears the token even when offline', () async {
      await tokens.write('tok');
      final repo = HttpAuthRepository(
        client({
          'POST /dc/auth/logout': (_) => FakeAdapter.status(500, {
            'error': {'code': 'server_error', 'message': 'x'},
          }),
        }),
        tokens,
        platform: 'android',
      );
      await repo.logout();
      expect(adapter.count('POST', '/dc/auth/logout'), 1);
      expect(await tokens.read(), isNull);
    });
  });

  group('entitlement', () {
    test('GET /dc/entitlement maps entitled and the reason', () async {
      await tokens.write('tok');
      var body = <String, Object?>{'entitled': true, 'reason': null};
      final repo = HttpEntitlementRepository(
        client({
          'GET /dc/entitlement': (_) => {'data': body},
        }),
      );

      expect(await repo.check(), const Entitlement(entitled: true));
      expect(adapter.sent.single.uri.toString(), 'http://api.test/api/v1/dc/entitlement');
      expect(adapter.sent.single.headers['Authorization'], 'Bearer tok');

      body = {'entitled': false, 'reason': 'subscription_inactive'};
      expect(await repo.check(), const Entitlement(entitled: false, reason: 'subscription_inactive'));

      body = {'reason': null};
      expect((await repo.check()).entitled, isFalse);

      // The live API's shape (backend ConsentAccessTest): `allowed`, which the app once ignored and so refused everyone.
      body = {'allowed': true, 'reason': null};
      expect(await repo.check(), const Entitlement(entitled: true));
      body = {'allowed': false, 'entitled': false, 'reason': 'account_inactive'};
      expect(await repo.check(), const Entitlement(entitled: false, reason: 'account_inactive'));
    });

    test('the entitlement middleware\'s refusal is «not entitled»; other failures throw', () async {
      var refusal = true;
      final repo = HttpEntitlementRepository(
        client({
          'GET /dc/entitlement': (_) => refusal
              ? FakeAdapter.status(403, {
                  'error': {'code': 'entitlement_required', 'message': 'x'},
                })
              : FakeAdapter.status(503, {
                  'error': {'code': 'maintenance', 'message': 'x'},
                }),
        }),
      );

      expect(await repo.check(), const Entitlement(entitled: false, reason: 'entitlement_required'));
      refusal = false;
      await expectLater(repo.check(), throwsA(isA<ApiError>().having((e) => e.status, 'status', 503)));
    });
  });
}
