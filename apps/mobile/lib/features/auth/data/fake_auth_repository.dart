import 'package:dl_core/fake/fake_latency.dart';

import '../domain/auth_models.dart';
import '../domain/auth_repository.dart';

/// Demo rules: 551234417 (or [demoEmail]) with [demoPassword] is Dr Ahmed, whose profile is complete. Any other
/// Saudi mobile can be activated with [demoActivationCode] and a new password, then goes through profile completion;
/// 500000000 is never invited.
class FakeAuthRepository implements AuthRepository {
  static const demoPhone = '551234417';
  static const demoEmail = 'ahmed@example.com';
  static const demoPassword = 'Demo-pass-2026';
  static const demoActivationCode = 'DEMO-2026';
  static const _notInvited = '500000000';

  final Map<String, DentistProfile> _profiles = {
    demoPhone: const DentistProfile(
      name: 'د. أحمد بن سعد الغامدي',
      specialty: 'جراحة وزراعة الأسنان',
      city: 'جدة',
      facility: 'مجمع ابتسامة الطبي (اسم تجريبي)',
      licenseNo: '21-RD-0045871',
    ),
  };
  final Map<String, String> _passwords = {demoPhone: demoPassword};
  String? _phone;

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
    if (_passwords[phone] != password) {
      throw const AuthException('invalid_credentials', 'بيانات الدخول غير صحيحة. تأكد من رقم الجوال أو البريد وكلمة المرور.');
    }
    _phone = phone;
    return Session(phone: phone, profile: _profiles[phone]);
  }

  @override
  Future<Session> activate(String phone, String code, String password) async {
    await fakeLatency();
    final number = nationalNumber(phone);
    final normalized = code.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    if (number == _notInvited || normalized != demoActivationCode.replaceAll('-', '')) {
      throw const AuthException('activation_invalid', 'رمز التفعيل غير صحيح أو انتهت صلاحيته. اطلب رمزًا جديدًا من إدارة المنصة.');
    }
    if (!isStrongPassword(password)) {
      throw const AuthException('validation_failed', 'كلمة المرور 10 أحرف على الأقل وتجمع بين حروف وأرقام.');
    }
    _passwords[number] = password;
    _phone = number;
    return Session(phone: number, profile: _profiles[number]);
  }

  /// The API's rule (the dashboard's too): 10+ characters with letters and numbers.
  static bool isStrongPassword(String p) => p.length >= 10 && RegExp('[A-Za-z]').hasMatch(p) && RegExp(r'\d').hasMatch(p);

  @override
  Future<Session> completeProfile(DentistProfile profile, {required bool acceptedTerms, required bool acceptedAiProcessing}) async {
    await fakeLatency();
    if (!acceptedTerms || !acceptedAiProcessing) {
      throw const AuthException('consent_required', 'الموافقة على الشروط والمعالجة الآلية مطلوبة لاستخدام التطبيق.');
    }
    final phone = _phone ?? demoPhone;
    _profiles[phone] = profile;
    // A new dentist has not accepted the demo NDA yet (FakeNdaRepository); Dr Ahmed has.
    return Session(phone: phone, profile: profile, needsNda: phone != demoPhone);
  }

  @override
  Future<void> logout() async {
    await fakeLatency(200);
    _phone = null;
  }

  @override
  Future<void> requestAccountDeletion() async {
    await fakeLatency();
    if (_phone != null) _profiles.remove(_phone);
    _phone = null;
  }

  @override
  Future<Session?> restore() async => null;
}
