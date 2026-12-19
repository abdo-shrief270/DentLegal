import 'dart:typed_data';

import 'package:dl_core/fake/fake_latency.dart';

import '../domain/clinic_models.dart';
import '../domain/clinic_repository.dart';
import 'clinic_mappers.dart' show ClinicServerText;
import 'fake_clinic_store.dart';
import 'http_clinic_repository.dart';

/// Fake mode: the contract's rules (roles, `last_owner`, logo limits, grants) over [FakeClinicStore]. The caller is
/// the signed-in demo account, found by its phone number.
class FakeClinicRepository implements ClinicRepository {
  FakeClinicRepository(this._store, this._phone);

  final FakeClinicStore _store;
  final String? Function() _phone;

  FakeUser get _me {
    final user = _store.userByPhone(_phone() ?? '');
    if (user == null) throw FakeClinicStore.error('unauthenticated', 401);
    return user;
  }

  FakeMembership _member(String clinicId, {bool manage = false, bool doctorsOnly = false}) {
    final m = _store.membership(clinicId, _me.id);
    if (m == null || m.status != MemberStatus.active || !_store.clinics.containsKey(clinicId)) throw FakeClinicStore.error('not_found', 404);
    if (manage && !m.role.canManage) throw FakeClinicStore.error('clinic_role_required', 403);
    if (doctorsOnly && !m.role.isDoctor) throw FakeClinicStore.error('clinic_role_required', 403);
    return m;
  }

  @override
  Future<ClinicContext> context() async {
    await fakeLatency(300);
    final me = _me;
    final mine = _store.memberships.where((m) => m.userId == me.id && m.status == MemberStatus.active);
    return ClinicContext(
      isStaff: me.staff,
      clinics: [
        for (final m in mine)
          ClinicAccess(
            clinic: _store.clinicFor(m.clinicId, m.role),
            doctors: me.staff
                ? [
                    for (final g in _store.grantsIn(m.clinicId).where((g) => g.staffUserId == me.id && g.permissions.isNotEmpty))
                      if (_store.membership(m.clinicId, g.doctorUserId) case final d? when d.status == MemberStatus.active && d.role.actsAsDoctor)
                        ContextDoctor(id: g.doctorUserId, name: _store.users[g.doctorUserId]!.name, permissions: g.permissions),
                  ]
                // A dentist acts for themselves only where they work as a doctor; an admin-only membership gives none.
                : [if (m.role.actsAsDoctor) ContextDoctor(id: me.id, name: me.name, permissions: StaffPermission.values.toSet())],
          ),
      ],
    );
  }

  @override
  Future<Clinic> createClinic(ClinicDraft draft) async {
    await fakeLatency();
    final me = _me;
    if (me.staff) throw FakeClinicStore.error('forbidden', 403);
    _validateName(draft);
    final id = _store.nextId('c');
    _store.clinics[id] = Clinic(
      id: id,
      nameAr: draft.nameAr.trim(),
      nameEn: draft.toJson()['name_en'] as String?,
      city: draft.toJson()['city'] as String?,
      address: draft.toJson()['address'] as String?,
      phone: draft.toJson()['phone'] as String?,
      licenceNo: draft.toJson()['licence_no'] as String?,
      isDemo: true,
      createdAt: DateTime.now().toUtc(),
    );
    _store.logos[id] = [];
    _store.memberships.add(FakeMembership(_store.nextId('m'), id, me.id, ClinicRole.owner, MemberStatus.active, createdAt: DateTime.now().toUtc()));
    return _store.clinicFor(id, ClinicRole.owner);
  }

  void _validateName(ClinicDraft draft) {
    if (draft.nameAr.trim().isEmpty) {
      throw FakeClinicStore.error('validation_failed', 422, {
        'fields': {
          'name_ar': ['required'],
        },
      });
    }
  }

  @override
  Future<Clinic> clinic(String clinicId) async {
    await fakeLatency(250);
    return _store.clinicFor(clinicId, _member(clinicId).role);
  }

  @override
  Future<Clinic> updateClinic(String clinicId, ClinicDraft draft) async {
    await fakeLatency();
    final m = _member(clinicId, manage: true);
    _validateName(draft);
    final j = draft.toJson();
    _store.clinics[clinicId] = _store.clinics[clinicId]!.copyWith(
      nameAr: draft.nameAr.trim(),
      nameEn: j['name_en'] as String?,
      city: j['city'] as String?,
      address: j['address'] as String?,
      phone: j['phone'] as String?,
      licenceNo: j['licence_no'] as String?,
    );
    return _store.clinicFor(clinicId, m.role);
  }

  @override
  Future<List<ClinicMember>> members(String clinicId) async {
    await fakeLatency(300);
    _member(clinicId, doctorsOnly: true);
    return [for (final m in _store.memberships.where((m) => m.clinicId == clinicId)) _store.memberOf(m)];
  }

  @override
  Future<ClinicMember> addDoctor(String clinicId, {required String login, ClinicRole role = ClinicRole.doctor}) async {
    await fakeLatency();
    final me = _member(clinicId, manage: true);
    final user = _store.userByLogin(login);
    if (user == null || user.staff) {
      throw FakeClinicStore.error('validation_failed', 422, {
        'fields': {
          'login': ['لا يوجد طبيب فعّال بهذا الرقم أو البريد.'],
        },
      });
    }
    if (_store.memberships.any((m) => m.clinicId == clinicId && m.userId == user.id)) {
      throw FakeClinicStore.error('validation_failed', 422, {
        'fields': {
          'login': [ClinicServerText.alreadyMember],
        },
      });
    }
    final m = FakeMembership(_store.nextId('m'), clinicId, user.id, role, MemberStatus.active, invitedBy: me.userId, createdAt: DateTime.now().toUtc());
    _store.memberships.add(m);
    return _store.memberOf(m);
  }

  @override
  Future<StaffInvite> inviteStaff(String clinicId, {required String name, required String phone}) async {
    await fakeLatency();
    final me = _member(clinicId, manage: true);
    if (!RegExp(r'^(\+?966|0)?5\d{8}$').hasMatch(phone.replaceAll(RegExp(r'[\s-]'), ''))) {
      throw FakeClinicStore.error('validation_failed', 422, {
        'fields': {
          'phone': [ClinicServerText.phoneInvalid],
        },
      });
    }
    var user = _store.userByPhone(phone);
    if (user != null && !user.staff) {
      throw FakeClinicStore.error('validation_failed', 422, {
        'fields': {
          'phone': ['${ClinicServerText.phoneTaken}؛ أضفه كطبيب أو استخدم رقمًا آخر.'],
        },
      });
    }
    if (user != null && _store.memberships.any((m) => m.clinicId == clinicId && m.userId == user!.id)) {
      throw FakeClinicStore.error('validation_failed', 422, {
        'fields': {
          'phone': [ClinicServerText.alreadyMember],
        },
      });
    }
    user ??= FakeUser(_store.nextId('u'), name.trim(), phone.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^(966|0)'), ''), null, staff: true);
    _store.users[user.id] = user;
    final m = FakeMembership(
      _store.nextId('m'),
      clinicId,
      user.id,
      ClinicRole.staff,
      MemberStatus.pending,
      invitedBy: me.userId,
      createdAt: DateTime.now().toUtc(),
    );
    _store.memberships.add(m);
    return StaffInvite(member: _store.memberOf(m), code: _store.newCode(m.id));
  }

  FakeMembership _target(String clinicId, String memberId) =>
      _store.memberships.where((m) => m.clinicId == clinicId && m.id == memberId).firstOrNull ?? (throw FakeClinicStore.error('not_found', 404));

  bool _isLastOwner(FakeMembership m) =>
      m.role == ClinicRole.owner &&
      m.status == MemberStatus.active &&
      _store.memberships.where((o) => o.clinicId == m.clinicId && o.role == ClinicRole.owner && o.status == MemberStatus.active).length == 1;

  @override
  Future<ClinicMember> updateMember(String clinicId, String memberId, {ClinicRole? role, MemberStatus? status}) async {
    await fakeLatency();
    _member(clinicId, manage: true);
    final m = _target(clinicId, memberId);
    final demotes = (role != null && role != ClinicRole.owner) || status == MemberStatus.suspended;
    if (demotes && _isLastOwner(m)) throw FakeClinicStore.error('last_owner', 409);
    if (role != null) m.role = role;
    if (status != null && m.status != MemberStatus.pending) m.status = status;
    return _store.memberOf(m);
  }

  @override
  Future<void> removeMember(String clinicId, String memberId) async {
    await fakeLatency();
    _member(clinicId, manage: true);
    final m = _target(clinicId, memberId);
    if (_isLastOwner(m)) throw FakeClinicStore.error('last_owner', 409);
    _store.memberships.remove(m);
    _store.codes.remove(m.id);
    for (final g in _store.grantsIn(clinicId).where((g) => g.staffUserId == m.userId || g.doctorUserId == m.userId).toList()) {
      _store.putGrant(clinicId, null, doctorUserId: g.doctorUserId, staffUserId: g.staffUserId);
    }
  }

  @override
  Future<AccessCode> reissueAccessCode(String clinicId, String memberId) async {
    await fakeLatency();
    _member(clinicId, manage: true);
    final m = _target(clinicId, memberId);
    if (m.role != ClinicRole.staff) throw FakeClinicStore.error('invalid_state', 409);
    return _store.newCode(m.id);
  }

  @override
  Future<List<StaffGrant>> grants(String clinicId) async {
    await fakeLatency(300);
    final me = _member(clinicId, doctorsOnly: true);
    final all = _store.grantsIn(clinicId);
    return (me.role.canManage ? all : all.where((g) => g.doctorUserId == me.userId)).toList();
  }

  @override
  Future<StaffGrant?> putGrant(String clinicId, {required String doctorUserId, required String staffUserId, required Set<StaffPermission> permissions}) async {
    await fakeLatency(250);
    final me = _member(clinicId, doctorsOnly: true);
    if (!me.role.canManage && doctorUserId != me.userId) throw FakeClinicStore.error('clinic_role_required', 403);
    if (permissions.isNotEmpty) {
      final doctor = _store.membership(clinicId, doctorUserId);
      if (doctor == null || doctor.status != MemberStatus.active || !doctor.role.actsAsDoctor) {
        throw FakeClinicStore.error('validation_failed', 422, {
          'fields': {
            'doctor_user_id': ['هذا الطبيب ليس طبيبًا فعّالًا في العيادة.'],
          },
        });
      }
      if (_store.membership(clinicId, staffUserId)?.role != ClinicRole.staff) {
        throw FakeClinicStore.error('validation_failed', 422, {
          'fields': {
            'staff_user_id': ['هذا الشخص ليس موظفًا في العيادة.'],
          },
        });
      }
    }
    final grant = permissions.isEmpty
        ? null
        : StaffGrant(
            id: _store.nextId('g'),
            doctorUserId: doctorUserId,
            staffUserId: staffUserId,
            permissions: permissions,
            grantedBy: me.userId,
            createdAt: DateTime.now().toUtc(),
          );
    _store.putGrant(clinicId, grant, doctorUserId: doctorUserId, staffUserId: staffUserId);
    return grant;
  }

  ClinicBranding _branding(String clinicId) => ClinicBranding(
    logos: List.of(_store.logos[clinicId] ?? const []),
    activeLogoId: _store.activeLogo[clinicId],
    logoMaxHeightMm: _store.clinics[clinicId]!.logoMaxHeightMm,
  );

  @override
  Future<ClinicBranding> branding(String clinicId) async {
    await fakeLatency(300);
    _member(clinicId);
    return _branding(clinicId);
  }

  static const maxLogoBytes = 2 * 1024 * 1024;

  @override
  Future<ClinicLogo> uploadLogo(String clinicId, {required Uint8List bytes, required String filename, bool activate = false}) async {
    await fakeLatency(700);
    _member(clinicId, manage: true);
    final ext = filename.toLowerCase().split('.').last;
    if (!const {'png', 'jpg', 'jpeg', 'webp', 'svg'}.contains(ext)) throw FakeClinicStore.error('logo_invalid', 422, {'reason': 'unsupported_type'});
    if (bytes.length > maxLogoBytes) throw FakeClinicStore.error('logo_invalid', 422, {'reason': 'too_large'});
    final ClinicLogo logo;
    if (ext == 'svg') {
      // The server rasterises SVG to 1200 px on the long edge; the fake shows its sample mark instead.
      logo = ClinicLogo(
        id: _store.nextId('l'),
        url: 'fake:mark',
        widthPx: 1200,
        heightPx: 1200,
        originalMime: 'image/svg+xml',
        createdAt: DateTime.now().toUtc(),
      );
    } else {
      final size = await FakeClinicStore.imageSize(bytes);
      if (size == null) throw FakeClinicStore.error('logo_invalid', 422, {'reason': 'unreadable'});
      final long = size.$1 > size.$2 ? size.$1 : size.$2;
      if (long < 200) throw FakeClinicStore.error('logo_invalid', 422, {'reason': 'too_small'});
      if (long > 4000) throw FakeClinicStore.error('logo_invalid', 422, {'reason': 'dimensions_too_large'});
      logo = ClinicLogo(
        id: _store.nextId('l'),
        url: 'fake:upload',
        widthPx: size.$1,
        heightPx: size.$2,
        originalMime: HttpClinicRepository.logoMime(filename),
        createdAt: DateTime.now().toUtc(),
        bytes: bytes,
      );
    }
    _store.logos[clinicId] = [logo, ...?_store.logos[clinicId]];
    if (activate) _store.activeLogo[clinicId] = logo.id;
    return logo;
  }

  @override
  Future<ClinicBranding> updateBranding(String clinicId, {String? activeLogoId, int? logoMaxHeightMm}) async {
    await fakeLatency(250);
    _member(clinicId, manage: true);
    if (activeLogoId != null) {
      if (!(_store.logos[clinicId] ?? const []).any((l) => l.id == activeLogoId)) {
        throw FakeClinicStore.error('validation_failed', 422, {
          'fields': {
            'active_logo_id': ['The selected active logo id is invalid.'],
          },
        });
      }
      _store.activeLogo[clinicId] = activeLogoId;
    }
    if (logoMaxHeightMm != null) {
      if (logoMaxHeightMm < LogoHeight.min || logoMaxHeightMm > LogoHeight.max) {
        throw FakeClinicStore.error('validation_failed', 422, {
          'fields': {
            'logo_max_height_mm': ['between'],
          },
        });
      }
      _store.clinics[clinicId] = _store.clinics[clinicId]!.copyWith(logoMaxHeightMm: logoMaxHeightMm);
    }
    return _branding(clinicId);
  }
}
