import 'package:dental_consent/core/router/app_router.dart';
import 'package:dental_consent/features/auth/domain/auth_models.dart';
import 'package:dental_consent/features/entitlement/presentation/entitlement_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const session = Session(
    phone: '551234417',
    profile: DoctorProfile(name: 'د. تجريبي', specialty: 'عام', city: 'جدة', facility: 'عيادة'),
  );

  test('signed out: everything goes to sign-in', () {
    for (final status in EntitlementStatus.values) {
      expect(redirectFor(null, status, Routes.home), Routes.signIn);
      expect(redirectFor(null, status, Routes.gate), Routes.signIn);
      expect(redirectFor(null, status, Routes.signIn), isNull);
    }
  });

  test('signed in: checking, then the gate or the app', () {
    expect(redirectFor(session, EntitlementStatus.checking, Routes.signIn), Routes.checking);
    expect(redirectFor(session, EntitlementStatus.checking, Routes.gate), isNull);
    expect(redirectFor(session, EntitlementStatus.denied, Routes.home), Routes.gate);
    expect(redirectFor(session, EntitlementStatus.failed, '/home/records'), Routes.gate);
    expect(redirectFor(session, EntitlementStatus.denied, Routes.gate), isNull);
    expect(redirectFor(session, EntitlementStatus.entitled, Routes.gate), Routes.home);
    expect(redirectFor(session, EntitlementStatus.entitled, Routes.signIn), Routes.home);
    expect(redirectFor(session, EntitlementStatus.entitled, '/home/records'), isNull);
    expect(redirectFor(session, EntitlementStatus.entitled, Routes.settings), isNull);
  });
}
