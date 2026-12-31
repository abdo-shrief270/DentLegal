import 'dart:typed_data';

import 'clinic_models.dart';

/// Clinics, members, grants and branding (docs/dental-consent-api.md §1–3). Failures throw `ApiError` with the
/// contract's codes (`clinic_role_required`, `last_owner`, `logo_invalid`, `validation_failed`, …).
abstract interface class ClinicRepository {
  /// `GET /dc/me/context`.
  Future<ClinicContext> context();

  /// `POST /dc/clinics`: the caller becomes its owner.
  Future<Clinic> createClinic(ClinicDraft draft);

  Future<Clinic> clinic(String clinicId);

  /// `PATCH /dc/clinics/{clinic}`.
  Future<Clinic> updateClinic(String clinicId, ClinicDraft draft);

  Future<List<ClinicMember>> members(String clinicId);

  /// Adds an existing active dentist by phone or email, as `doctor` or `admin`.
  Future<ClinicMember> addDoctor(String clinicId, {required String login, ClinicRole role = ClinicRole.doctor});

  /// Invites an employee; the access code comes back once.
  Future<StaffInvite> inviteStaff(String clinicId, {required String name, required String phone});

  Future<ClinicMember> updateMember(String clinicId, String memberId, {ClinicRole? role, MemberStatus? status});

  Future<void> removeMember(String clinicId, String memberId);

  /// A new access code for an employee; the old one stops working.
  Future<AccessCode> reissueAccessCode(String clinicId, String memberId);

  Future<List<StaffGrant>> grants(String clinicId);

  /// Replaces what [staffUserId] may do for [doctorUserId]. An empty set revokes the grant (null result).
  Future<StaffGrant?> putGrant(String clinicId, {required String doctorUserId, required String staffUserId, required Set<StaffPermission> permissions});

  Future<ClinicBranding> branding(String clinicId);

  /// `POST …/branding/logo` (multipart `file`).
  Future<ClinicLogo> uploadLogo(String clinicId, {required Uint8List bytes, required String filename, bool activate = false});

  /// `PATCH …/branding`.
  Future<ClinicBranding> updateBranding(String clinicId, {String? activeLogoId, int? logoMaxHeightMm});
}
