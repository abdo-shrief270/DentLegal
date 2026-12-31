import 'package:dl_core/fake/fake_latency.dart';

import '../domain/auth_models.dart';
import '../domain/auth_repository.dart';

/// Fake mode (`MOCK_DATA`), synthetic data only. The same demo account as the DentLegal app's fake: 551234417 (or
/// [demoEmail]) with [demoPassword] is Dr Ahmed, whose account is active. [demoNotActivePhone] is invited but has
/// not activated in DentLegal yet. [demoNoClinicPhone] is a doctor without a clinic yet (the «create your first clinic»
/// screen), and [demoStaffPhone] a clinic employee who already activated their access code (same password).
class FakeAuthRepository implements AuthRepository {
  static const demoPhone = '551234417';
  static const demoEmail = 'ahmed@example.com';
  static const demoPassword = 'Demo-pass-2026';
  static const demoNotActivePhone = '551110001';
  static const demoNoClinicPhone = '551230010';
  static const demoStaffPhone = '551230077';

  static const _noClinicProfile = DoctorProfile(
    name: 'د. ليان العمري',
    specialty: 'تقويم الأسنان',
    city: 'الرياض',
    facility: 'عيادة ليان لتقويم الأسنان (اسم تجريبي)',
  );

  static const _profile = DoctorProfile(
    name: 'د. أحمد بن سعد الغامدي',
    specialty: 'جراحة وزراعة الأسنان',
    city: 'جدة',
    facility: 'مجمع ابتسامة الطبي (اسم تجريبي)',
    licenseNo: '21-RD-0045871',
  );

  /// "+966 55 123 4417", "0551234417" → "551234417"; anything else unchanged.
  static String nationalNumber(String input) {
    final digits = input.replaceAll(RegExp(r'[\s\-()]'), '');
    return digits.replaceFirst(RegExp(r'^(\+|00)?966'), '').replaceFirst(RegExp(r'^0(?=5)'), '');
  }

  @override
  Future<Session> login(String login, String password) async {
    await fakeLatency();
    final id = login.trim().toLowerCase();
    final phone = id == demoEmail ? demoPhone : nationalNumber(id);
    if (phone == demoNotActivePhone) throw const AuthException(AuthException.accountNotActive);
    if (password != demoPassword) throw const AuthException(AuthException.invalidCredentials);
    return switch (phone) {
      demoPhone => const Session(phone: demoPhone, profile: _profile),
      demoNoClinicPhone => const Session(phone: demoNoClinicPhone, profile: _noClinicProfile),
      demoStaffPhone => const Session(phone: demoStaffPhone, role: SessionRole.clinicStaff, name: 'سارة القحطاني'),
      _ => throw const AuthException(AuthException.invalidCredentials),
    };
  }

  @override
  Future<void> logout() => fakeLatency(200);

  @override
  Future<Session?> restore() async => null;
}
