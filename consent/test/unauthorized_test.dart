import 'package:dental_consent/features/auth/data/http_auth_repository.dart';
import 'package:dental_consent/features/auth/presentation/auth_controller.dart';
import 'package:dental_consent/features/clinics/presentation/clinic_providers.dart';
import 'package:dental_consent/features/entitlement/data/http_entitlement_repository.dart';
import 'package:dental_consent/features/entitlement/presentation/entitlement_providers.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_providers.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:dl_core/security/app_lock.dart';
import 'package:dl_core/security/biometrics.dart';
import 'package:dl_core/session/app_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';
import 'support/fake_adapter.dart';

class _Bio implements Biometrics {
  final reasons = <String>[];

  @override
  Future<bool> available() async => true;

  @override
  Future<bool> authenticate(String reason) async {
    reasons.add(reason);
    return true;
  }
}

/// The real HTTP repositories over a fake server: a 401 anywhere returns the app to sign-in (the API client's
/// `onUnauthorized`), and dl_core's lock sees the app's session.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final me = {
    'id': 'u1',
    'name': 'د. تجريبي',
    'phone': '+966551234417',
    'role': 'dentist',
    'needs_profile': false,
    'profile': {'specialty': 'عام', 'city': 'جدة', 'facility_name': 'عيادة تجريبية', 'scfhs_license_no': null},
  };

  testWidgets('a 401 signs the doctor out and shows the sign-in screen', (tester) async {
    final tokens = MemoryTokenStore();
    var revoked = false;
    final adapter = FakeAdapter({
      'POST /auth/login': (_) => {
        'data': {'token': 'tok-1', 'needs_profile': false, 'user': me},
      },
      'GET /dc/entitlement': (_) => {
        'data': {'entitled': true, 'reason': null},
      },
      'GET /dc/me': (_) => revoked
          ? FakeAdapter.status(401, {
              'error': {'code': 'unauthenticated', 'message': 'انتهت الجلسة.'},
            })
          : {'data': me},
    });
    final api = ApiClient(tokens: tokens, baseUrl: 'http://api.test')..dio.httpClientAdapter = adapter;
    final c = makeContainer(
      tokens: tokens,
      extra: [
        apiClientProvider.overrideWithValue(api),
        authRepositoryProvider.overrideWithValue(HttpAuthRepository(api, tokens, platform: 'web')),
        entitlementRepositoryProvider.overrideWithValue(HttpEntitlementRepository(api)),
      ],
    );
    await startApp(tester, c);

    await tester.runAsync(() => c.read(authControllerProvider.notifier).login('0551234417', 'Dent-pass-2026'));
    await tester.runAsync(() => c.read(entitlementProvider.future));
    await tester.runAsync(() => c.read(clinicContextProvider.future));
    await waitFor(tester, find.text('إقرار جديد'));
    expect(await tokens.read(), 'tok-1');
    expect(c.read(appSessionProvider).isSignedIn, isTrue);

    // The token is revoked by an admin: the next request answers 401.
    revoked = true;
    await tester.runAsync(() => expectLater(api.get<Json>('/dc/me'), throwsA(anything)));
    await waitFor(tester, find.byKey(const Key('sign-in-submit')));
    expect(c.read(authControllerProvider), isNull);
    expect(c.read(appSessionProvider).isSignedIn, isFalse);
    expect(await tokens.read(), isNull);
  });

  test('the biometric lock uses the app session and the localised prompt', () async {
    final bio = _Bio();
    final c = makeContainer(biometrics: bio, lockSettings: MemoryLockSettings());
    await c.read(authControllerProvider.notifier).login('551234417', 'Demo-pass-2026');
    await c.read(appLockProvider.notifier).init();
    expect(c.read(appLockProvider).locked, isTrue);

    await c.read(appLockProvider.notifier).unlock();
    expect(bio.reasons.single, 'افتح Dental Consent');

    await c.read(appLockProvider.notifier).signInInstead();
    expect(c.read(authControllerProvider), isNull);
  });
}
