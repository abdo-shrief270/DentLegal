import 'package:dental_consent/core/router/app_router.dart';
import 'package:dental_consent/features/auth/data/fake_auth_repository.dart';
import 'package:dental_consent/features/auth/domain/auth_models.dart';
import 'package:dental_consent/features/clinics/data/fake_clinic_store.dart';
import 'package:dental_consent/features/clinics/domain/clinic_models.dart';
import 'package:dental_consent/features/clinics/presentation/clinic_providers.dart';
import 'package:dental_consent/features/entitlement/presentation/entitlement_providers.dart';
import 'package:dl_core/config/core_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';

/// After sign-in and the entitlement check: `GET /dc/me/context`, then the first clinic, the picker or home; the
/// choice is kept on the device under `consent.`; the switcher changes it. Fake data.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const mainName = 'مجمع ابتسامة الطبي (اسم تجريبي)';
  const branchName = 'عيادة الروضة لطب الأسنان (تجريبية)';

  testWidgets('a doctor in two clinics chooses one; the choice is saved as consent.clinic_id; the switcher changes it', (tester) async {
    final c = makeContainer(selection: PrefsClinicSelectionStore(const CoreConfig(keyPrefix: 'consent')));
    await startApp(tester, c);
    await signIn(tester, FakeAuthRepository.demoPhone, FakeAuthRepository.demoPassword);

    await waitFor(tester, find.text('اختر العيادة'));
    expect(c.read(clinicGateProvider), ClinicGate.choose);
    expect(find.byKey(const Key('clinic-option-${FakeClinicStore.mainClinicId}')), findsOneWidget);
    expect(find.text('المالك'), findsOneWidget);
    expect(find.text('طبيب'), findsOneWidget);

    await tester.tap(find.byKey(const Key('clinic-option-${FakeClinicStore.branchClinicId}')));
    await waitFor(tester, find.text('مرحبًا، د. أحمد بن سعد الغامدي'));
    expect(find.descendant(of: find.byKey(const Key('clinic-switcher')), matching: find.text(branchName)), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('consent.clinic_id'), FakeClinicStore.branchClinicId);
    expect(c.read(clinicScopeProvider)?.headers!.clinicId, FakeClinicStore.branchClinicId);
    expect(c.read(clinicScopeProvider)?.headers!.doctorId, isNull);

    await tester.tap(find.byKey(const Key('clinic-switcher')));
    await waitFor(tester, find.text('تبديل العيادة'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('clinic-option-${FakeClinicStore.mainClinicId}')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('clinic-switcher')), matching: find.text(mainName)), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('consent.clinic_id'), FakeClinicStore.mainClinicId);
  });

  testWidgets('a doctor without a clinic creates the first one, pre-filled from the DentLegal profile', (tester) async {
    final c = makeContainer(selection: MemoryClinicSelectionStore());
    await startApp(tester, c);
    await signIn(tester, FakeAuthRepository.demoNoClinicPhone, FakeAuthRepository.demoPassword);

    await waitFor(tester, find.text('أنشئ عيادتك الأولى'));
    final name = tester.widget<TextFormField>(find.byKey(const Key('clinic-form-name-ar')));
    expect(name.controller?.text, 'عيادة ليان لتقويم الأسنان (اسم تجريبي)');
    expect(tester.widget<TextFormField>(find.byKey(const Key('clinic-form-city'))).controller?.text, 'الرياض');

    await tester.enterText(find.byKey(const Key('clinic-form-name-en')), 'Layan Orthodontics (demo)');
    await tester.tap(find.byKey(const Key('clinic-form-submit')));
    await waitFor(tester, find.text('مرحبًا، د. ليان العمري'));
    expect(find.descendant(of: find.byKey(const Key('clinic-switcher')), matching: find.text('عيادة ليان لتقويم الأسنان (اسم تجريبي)')), findsOneWidget);
    expect(c.read(clinicScopeProvider)?.role, ClinicRole.owner);
  });

  testWidgets('an employee chooses the doctor to act for; X-Doctor-Id follows; the clinic is read-only for them', (tester) async {
    final c = makeContainer(selection: MemoryClinicSelectionStore());
    await startApp(tester, c);
    await signIn(tester, FakeAuthRepository.demoStaffPhone, FakeAuthRepository.demoPassword);

    // One clinic: straight to its doctors.
    await waitFor(tester, find.byKey(const Key('doctor-option-u-faisal')));
    expect(find.byKey(const Key('doctor-option-u-ahmed')), findsOneWidget);
    expect(find.text('4 صلاحيات'), findsOneWidget);

    await tester.tap(find.byKey(const Key('doctor-option-u-faisal')));
    await waitFor(tester, find.text('مرحبًا، سارة القحطاني'));
    expect(find.text('تعمل لحساب د. فيصل الشهري'), findsOneWidget);
    final headers = c.read(clinicScopeProvider)!.headers!;
    expect((headers.clinicId, headers.doctorId), (FakeClinicStore.mainClinicId, 'u-faisal'));

    await tester.tap(find.text('الإعدادات'));
    await waitFor(tester, find.byKey(const Key('settings-clinic-details')));
    expect(find.byKey(const Key('settings-clinic-branding')), findsOneWidget);
    expect(find.byKey(const Key('settings-clinic-members')), findsNothing);
    expect(find.byKey(const Key('settings-clinic-grants')), findsNothing);
  });

  test('resolveScope: a saved valid choice, else the only clinic and doctor, else ask', () {
    ClinicAccess access(String id, List<String> doctors) => ClinicAccess(
      clinic: Clinic(id: id, nameAr: id),
      doctors: [for (final d in doctors) ContextDoctor(id: d, name: d)],
    );
    final two = ClinicContext(
      isStaff: false,
      clinics: [
        access('a', ['me']),
        access('b', ['me']),
      ],
    );
    expect(resolveScope(two, (clinicId: null, doctorId: null)), isNull);
    expect(resolveScope(two, (clinicId: 'gone', doctorId: null)), isNull);
    expect(resolveScope(two, (clinicId: 'b', doctorId: null))?.clinic.id, 'b');

    final one = ClinicContext(
      isStaff: false,
      clinics: [
        access('a', ['me']),
      ],
    );
    expect(resolveScope(one, (clinicId: null, doctorId: null))?.clinic.id, 'a');

    final staff = ClinicContext(
      isStaff: true,
      clinics: [
        access('a', ['d1', 'd2']),
      ],
    );
    expect(resolveScope(staff, (clinicId: 'a', doctorId: null)), isNull);
    expect(resolveScope(staff, (clinicId: 'a', doctorId: 'd2'))?.headers!.doctorId, 'd2');
    expect(resolveScope(ClinicContext(isStaff: true, clinics: [access('a', [])]), (clinicId: 'a', doctorId: null)), isNull);
  });

  test('the router holds entitled users at the clinic step until a clinic is chosen, and allows the activation signed out', () {
    const session = Session(phone: '551234417');
    for (final gate in [ClinicGate.checking, ClinicGate.failed, ClinicGate.none, ClinicGate.choose]) {
      expect(redirectFor(session, EntitlementStatus.entitled, Routes.home, clinic: gate), Routes.clinicGate);
      expect(redirectFor(session, EntitlementStatus.entitled, Routes.clinicGate, clinic: gate), isNull);
    }
    expect(redirectFor(session, EntitlementStatus.entitled, Routes.clinicGate), Routes.home);
    expect(redirectFor(session, EntitlementStatus.entitled, '/clinics/c-1/branding'), isNull);
    expect(redirectFor(session, EntitlementStatus.denied, Routes.clinicGate, clinic: ClinicGate.none), Routes.gate);
    expect(redirectFor(null, EntitlementStatus.checking, Routes.staffActivate), isNull);
    expect(redirectFor(null, EntitlementStatus.checking, Routes.clinicGate), Routes.signIn);
    expect(redirectFor(session, EntitlementStatus.entitled, Routes.staffActivate), Routes.home);
  });
}
