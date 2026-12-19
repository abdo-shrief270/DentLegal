import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dl_core/api/api_error.dart';

import '../../auth/data/fake_auth_repository.dart';
import '../domain/clinic_models.dart';
import '../../../core/demo/store_screenshots.dart';

/// The fake back end's clinics, members, grants, logos and access codes (fake mode, synthetic data only), shared by
/// the fake clinic and employee-activation repositories so an invited employee can activate in the same run.
///
/// Dr Ahmed (the demo account) owns «مجمع ابتسامة الطبي» and is a doctor at «عيادة الروضة»: two clinics, so the
/// picker shows. Sara is an employee acting for two doctors. Reem is invited and can activate with [reemCode].
class FakeClinicStore {
  FakeClinicStore() {
    _seed();
  }

  static const mainClinicId = 'c-ibtisama';
  static const branchClinicId = 'c-rawdah';
  static const reemPhone = '551230088';
  static const reemCode = 'RZ7K-4MPQ';

  /// An active dentist who isn't in the main clinic yet (adding a doctor by phone or email).
  static const freeDoctorPhone = '551230030';
  static const freeDoctorEmail = 'majed@example.com';

  final _random = Random();
  final users = <String, FakeUser>{};
  final clinics = <String, Clinic>{};
  final memberships = <FakeMembership>[];
  final grants = <StaffGrant>[];
  final logos = <String, List<ClinicLogo>>{};
  final activeLogo = <String, String?>{};

  /// Membership id → its current access code and expiry.
  final codes = <String, AccessCode>{};
  int _seq = 100;

  String nextId(String prefix) => '$prefix-${_seq++}';

  void _seed() {
    final created = DateTime.utc(2026, 11, 2, 9);
    for (final u in const [
      FakeUser('u-ahmed', 'د. أحمد بن سعد الغامدي', FakeAuthRepository.demoPhone, FakeAuthRepository.demoEmail),
      FakeUser('u-huda', 'د. هدى العتيبي', '551230021', 'huda@example.com'),
      FakeUser('u-faisal', 'د. فيصل الشهري', '551230022', 'faisal@example.com'),
      FakeUser('u-khalid', 'د. خالد المالكي', '551230023', 'khalid@example.com'),
      FakeUser('u-majed', 'د. ماجد الحربي', freeDoctorPhone, freeDoctorEmail),
      FakeUser('u-layan', 'د. ليان العمري', FakeAuthRepository.demoNoClinicPhone, 'layan@example.com'),
      FakeUser('u-sara', 'سارة القحطاني', FakeAuthRepository.demoStaffPhone, null, staff: true),
      FakeUser('u-reem', 'ريم الزهراني', reemPhone, null, staff: true),
      FakeUser('u-noura', 'نورة الدوسري', '551230099', null, staff: true),
    ]) {
      users[u.id] = u;
    }

    clinics[mainClinicId] = Clinic(
      id: mainClinicId,
      nameAr: storeText('مجمع ابتسامة الطبي (اسم تجريبي)'),
      nameEn: storeText('Ibtisama Medical Complex (demo)'),
      city: 'جدة',
      address: storeText('حي الروضة، شارع الأمير سلطان (عنوان تجريبي)'),
      phone: '+966 12 000 0417',
      licenceNo: 'DEMO-FAC-0417',
      isDemo: true,
      createdAt: created,
    );
    clinics[branchClinicId] = Clinic(
      id: branchClinicId,
      nameAr: storeText('عيادة الروضة لطب الأسنان (تجريبية)'),
      nameEn: storeText('Al Rawdah Dental Clinic (demo)'),
      city: 'جدة',
      logoMaxHeightMm: 15,
      isDemo: true,
      createdAt: created,
    );

    void member(String id, String clinic, String user, ClinicRole role, [MemberStatus status = MemberStatus.active]) =>
        memberships.add(FakeMembership(id, clinic, user, role, status, createdAt: created));
    member('m-1', mainClinicId, 'u-ahmed', ClinicRole.owner);
    member('m-2', mainClinicId, 'u-huda', ClinicRole.admin);
    member('m-3', mainClinicId, 'u-faisal', ClinicRole.doctor);
    member('m-4', mainClinicId, 'u-sara', ClinicRole.staff);
    member('m-5', mainClinicId, 'u-reem', ClinicRole.staff, MemberStatus.pending);
    member('m-6', branchClinicId, 'u-khalid', ClinicRole.owner);
    member('m-7', branchClinicId, 'u-ahmed', ClinicRole.doctor);
    member('m-8', branchClinicId, 'u-noura', ClinicRole.staff);
    codes['m-5'] = AccessCode(code: reemCode, expiresAt: DateTime.now().toUtc().add(const Duration(hours: 72)));

    grants.addAll([
      StaffGrant(
        id: 'g-1',
        doctorUserId: 'u-ahmed',
        staffUserId: 'u-sara',
        permissions: {StaffPermission.patientsManage, StaffPermission.consentsPrepare, StaffPermission.consentsSignSession, StaffPermission.consentsView},
        grantedBy: 'u-ahmed',
        createdAt: created,
      ),
      StaffGrant(
        id: 'g-2',
        doctorUserId: 'u-faisal',
        staffUserId: 'u-sara',
        permissions: {StaffPermission.consentsView, StaffPermission.consentsDownload},
        grantedBy: 'u-faisal',
        createdAt: created,
      ),
      StaffGrant(id: 'g-3', doctorUserId: 'u-khalid', staffUserId: 'u-noura', permissions: StaffPermission.values.toSet(), grantedBy: 'u-khalid'),
      // Granted while Reem's invitation is pending, so she can work as soon as she activates.
      StaffGrant(
        id: 'g-4',
        doctorUserId: 'u-ahmed',
        staffUserId: 'u-reem',
        permissions: {StaffPermission.patientsManage, StaffPermission.consentsPrepare},
        grantedBy: 'u-ahmed',
      ),
    ]);
    _grantClinic.addAll({'g-1': mainClinicId, 'g-2': mainClinicId, 'g-3': branchClinicId, 'g-4': mainClinicId});

    logos[mainClinicId] = [
      ClinicLogo(id: 'l-wide', url: 'fake:wide', widthPx: 1200, heightPx: 360, originalMime: 'image/svg+xml', createdAt: created),
      ClinicLogo(id: 'l-mark', url: 'fake:mark', widthPx: 800, heightPx: 800, originalMime: 'image/png', createdAt: created),
    ];
    activeLogo[mainClinicId] = 'l-wide';
    logos[branchClinicId] = [];
  }

  /// Grant id → clinic id.
  final _grantClinic = <String, String>{};

  FakeUser? userByPhone(String phone) => users.values.where((u) => u.phone == FakeAuthRepository.nationalNumber(phone)).firstOrNull;

  FakeUser? userByLogin(String login) {
    final l = login.trim().toLowerCase();
    return users.values.where((u) => u.email == l).firstOrNull ?? userByPhone(l);
  }

  FakeMembership? membership(String clinicId, String userId) =>
      memberships.where((m) => m.clinicId == clinicId && m.userId == userId && m.status != MemberStatus.pending).firstOrNull;

  Iterable<StaffGrant> grantsIn(String clinicId) => grants.where((g) => _grantClinic[g.id] == clinicId);

  void putGrant(String clinicId, StaffGrant? grant, {required String doctorUserId, required String staffUserId}) {
    final old = grantsIn(clinicId).where((g) => g.doctorUserId == doctorUserId && g.staffUserId == staffUserId).firstOrNull;
    if (old != null) {
      grants.remove(old);
      _grantClinic.remove(old.id);
    }
    if (grant != null) {
      grants.add(grant);
      _grantClinic[grant.id] = clinicId;
    }
  }

  Clinic clinicFor(String clinicId, ClinicRole role) {
    final c = clinics[clinicId]!;
    final active = activeLogo[clinicId];
    return c.copyWith(myRole: role, activeLogo: logos[clinicId]?.where((l) => l.id == active).firstOrNull);
  }

  ClinicMember memberOf(FakeMembership m) {
    final u = users[m.userId]!;
    return ClinicMember(
      id: m.id,
      userId: u.id,
      name: u.name,
      phoneLast4: u.phone.substring(u.phone.length - 4),
      email: u.email == null ? null : '${u.email![0]}***@${u.email!.split('@').last}',
      role: m.role,
      status: m.status,
      invitedBy: m.invitedBy,
      createdAt: m.createdAt,
    );
  }

  /// `XXXX-XXXX` without look-alike characters, valid 72 hours.
  AccessCode newCode(String membershipId) {
    const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    String part() => List.generate(4, (_) => alphabet[_random.nextInt(alphabet.length)]).join();
    final code = AccessCode(code: '${part()}-${part()}', expiresAt: DateTime.now().toUtc().add(const Duration(hours: 72)));
    codes[membershipId] = code;
    return code;
  }

  /// Pixel size of an uploaded raster logo, or null when it can't be read.
  static Future<(int, int)?> imageSize(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final size = (frame.image.width, frame.image.height);
      frame.image.dispose();
      codec.dispose();
      return size;
    } on Object {
      return null;
    }
  }

  static ApiError error(String code, int status, [Map<String, dynamic> details = const {}]) => ApiError(code, code, status: status, details: details);
}

class FakeUser {
  const FakeUser(this.id, this.name, this.phone, this.email, {this.staff = false});

  final String id;
  final String name;
  final String phone;
  final String? email;
  final bool staff;
}

class FakeMembership {
  FakeMembership(this.id, this.clinicId, this.userId, this.role, this.status, {this.invitedBy, this.createdAt});

  final String id;
  final String clinicId;
  final String userId;
  ClinicRole role;
  MemberStatus status;
  final String? invitedBy;
  final DateTime? createdAt;
}
