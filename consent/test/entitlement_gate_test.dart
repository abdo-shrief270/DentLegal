import 'package:dental_consent/features/auth/data/fake_auth_repository.dart';
import 'package:dental_consent/features/auth/presentation/auth_controller.dart';
import 'package:dental_consent/features/entitlement/domain/entitlement.dart';
import 'package:dental_consent/features/entitlement/presentation/entitlement_providers.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';

/// A test double for `GET /dc/entitlement`: denies, fails or allows, as the test says.
class _Entitlements implements EntitlementRepository {
  Object answer = const Entitlement(entitled: false, reason: 'entitlement_required');
  int calls = 0;

  @override
  Future<Entitlement> check() async {
    calls++;
    final a = answer;
    if (a is Entitlement) return a;
    throw a;
  }
}

/// A signed-in doctor without an active DentLegal subscription stops at the gate, which offers retry and sign-out.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('not entitled → the gate; retry once entitled → home', (tester) async {
    final entitlements = _Entitlements();
    final c = makeContainer(extra: [entitlementRepositoryProvider.overrideWithValue(entitlements)]);
    await startApp(tester, c);

    await signIn(tester, FakeAuthRepository.demoPhone, FakeAuthRepository.demoPassword);
    await waitFor(tester, find.text('الاشتراك مطلوب'));
    expect(find.textContaining('تحتاج خدمة Dental Consent إلى اشتراك فعّال في DentLegal'), findsOneWidget);
    expect(find.text('إقرار جديد'), findsNothing);

    // Still denied: the gate stays.
    await tester.tap(find.byKey(const Key('gate-retry')));
    await tester.pump(const Duration(seconds: 1));
    expect(entitlements.calls, 2);
    expect(find.text('الاشتراك مطلوب'), findsOneWidget);

    entitlements.answer = const Entitlement(entitled: true);
    await tester.tap(find.byKey(const Key('gate-retry')));
    await waitFor(tester, find.text('إقرار جديد'));
    expect(entitlements.calls, 3);
  });

  testWidgets('a failed check says so, and sign-out returns to sign-in', (tester) async {
    final entitlements = _Entitlements()..answer = ApiError.network;
    final c = makeContainer(extra: [entitlementRepositoryProvider.overrideWithValue(entitlements)]);
    await startApp(tester, c);

    await signIn(tester, FakeAuthRepository.demoPhone, FakeAuthRepository.demoPassword);
    await waitFor(tester, find.text('تعذّر التحقق من الاشتراك'));

    await tester.tap(find.byKey(const Key('gate-sign-out')));
    await waitFor(tester, find.byKey(const Key('sign-in-submit')));
    expect(c.read(authControllerProvider), isNull);
  });
}
