import 'package:dental_consent/features/auth/domain/auth_models.dart';
import 'package:dental_consent/features/auth/presentation/auth_controller.dart';
import 'package:dental_consent/features/clinics/data/fake_clinic_store.dart';
import 'package:dental_consent/features/clinics/domain/clinic_models.dart';
import 'package:dental_consent/features/clinics/presentation/clinic_providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';

/// An employee's first sign-in from the sign-in screen with the clinic's one-time access code. Fake data: Reem was
/// invited to the main clinic and Dr Ahmed already granted her access.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> fill(WidgetTester tester, {required String code, String password = 'Staff-pass-2026', String? confirm}) async {
    await tester.enterText(find.byKey(const Key('activate-phone')), '0${FakeClinicStore.reemPhone}');
    await tester.enterText(find.byKey(const Key('activate-code')), code);
    await tester.enterText(find.byKey(const Key('activate-password')), password);
    await tester.enterText(find.byKey(const Key('activate-confirm')), confirm ?? password);
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('activate-submit')));
    await tester.tap(find.byKey(const Key('activate-submit')));
    await tester.pump();
  }

  testWidgets('«have an access code?» → activation: wrong code refused, then signed in as the employee and home', (tester) async {
    final c = makeContainer();
    await startApp(tester, c);
    await waitFor(tester, find.byKey(const Key('sign-in-staff-activate')));
    expect(find.text('لديك رمز دخول من العيادة؟'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('sign-in-staff-activate')));
    await tester.tap(find.byKey(const Key('sign-in-staff-activate')));
    await waitFor(tester, find.byKey(const Key('activate-submit')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('تفعيل حساب موظف'), findsOneWidget);

    // Mismatched passwords never reach the server.
    await fill(tester, code: FakeClinicStore.reemCode, confirm: 'Other-pass-2026');
    expect(find.text('كلمتا المرور غير متطابقتين.'), findsOneWidget);

    await fill(tester, code: 'AAAA-BBBB');
    await waitFor(tester, find.byKey(const Key('activate-error')));
    expect(find.textContaining('رمز الدخول غير صحيح'), findsOneWidget);
    expect(c.read(authControllerProvider), isNull);

    // Lower case and without the dash is accepted.
    await fill(tester, code: 'rz7k4mpq');
    await waitFor(tester, find.text('مرحبًا، ريم الزهراني'));
    expect(c.read(authControllerProvider)?.role, SessionRole.clinicStaff);
    expect(find.text('تعمل لحساب د. أحمد بن سعد الغامدي'), findsOneWidget);
    expect(c.read(clinicScopeProvider)?.headers!.doctorId, 'u-ahmed');
    final store = c.read(fakeClinicStoreProvider);
    expect(store.memberships.singleWhere((m) => m.id == 'm-5').status, MemberStatus.active);
    expect(store.codes.containsKey('m-5'), isFalse, reason: 'the code works once');
  });
}
