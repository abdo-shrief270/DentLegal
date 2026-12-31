import 'package:dl_core/api/api_client.dart';

import '../domain/clinic_models.dart';

/// The API's JSON (backend Consent resources: Clinic, Member, Grant, Logo; docs/dental-consent-api.md §1–3) → the app's models.
abstract final class ClinicMappers {
  static DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;

  static int _int(Object? v, int fallback) => v is num ? v.toInt() : (v is String ? int.tryParse(v) ?? fallback : fallback);

  static ClinicLogo logo(Json j) => ClinicLogo(
    id: j['id'] as String,
    url: j['url'] as String? ?? '',
    widthPx: _int(j['width_px'], 0),
    heightPx: _int(j['height_px'], 0),
    originalMime: j['original_mime'] as String?,
    createdAt: date(j['created_at']),
  );

  static Clinic clinic(Json j) => Clinic(
    id: j['id'] as String,
    nameAr: j['name_ar'] as String? ?? '',
    nameEn: j['name_en'] as String?,
    city: j['city'] as String?,
    address: j['address'] as String?,
    phone: j['phone'] as String?,
    licenceNo: j['licence_no'] as String?,
    status: j['status'] as String? ?? 'active',
    isDemo: j['is_demo'] == true,
    logoMaxHeightMm: LogoHeight.clamp(_int(j['logo_max_height_mm'], 18)),
    activeLogo: j['active_logo'] is Map ? logo((j['active_logo'] as Map).cast<String, dynamic>()) : null,
    myRole: ClinicRole.parse(j['my_role']),
    createdAt: date(j['created_at']),
  );

  static ClinicContext context(Json j) => ClinicContext(
    isStaff: j['role'] == 'clinic_staff',
    clinics: [
      for (final entry in (j['clinics'] as List? ?? const []).cast<Map>())
        ClinicAccess(
          clinic: clinic((entry['clinic'] as Map).cast<String, dynamic>()),
          doctors: [
            for (final d in (entry['doctors'] as List? ?? const []).cast<Map>())
              ContextDoctor(
                id: d['id'] as String,
                name: d['name'] as String? ?? '',
                permissions: StaffPermission.parseAll((d['permissions'] as List? ?? const [])),
              ),
          ],
        ),
    ],
  );

  static ClinicMember member(Json j) {
    final user = (j['user'] as Map?)?.cast<String, dynamic>() ?? const {};
    return ClinicMember(
      id: j['id'] as String,
      userId: user['id'] as String? ?? '',
      name: user['name'] as String? ?? '',
      phoneLast4: user['phone_last4'] as String?,
      email: user['email'] as String?,
      role: ClinicRole.parse(j['role']),
      status: MemberStatus.parse(j['status']),
      invitedBy: j['invited_by'] as String?,
      createdAt: date(j['created_at']),
    );
  }

  static AccessCode accessCode(Json j) => AccessCode(code: j['access_code'] as String, expiresAt: date(j['expires_at']));

  static StaffGrant grant(Json j) => StaffGrant(
    id: j['id'] as String,
    doctorUserId: j['doctor_user_id'] as String,
    staffUserId: j['staff_user_id'] as String,
    permissions: StaffPermission.parseAll((j['permissions'] as List? ?? const [])),
    grantedBy: j['granted_by'] as String?,
    createdAt: date(j['created_at']),
  );

  static ClinicBranding branding(Json j) => ClinicBranding(
    logos: [for (final l in (j['logos'] as List? ?? const []).cast<Map>()) logo(l.cast<String, dynamic>())],
    activeLogoId: j['active_logo_id'] as String?,
    logoMaxHeightMm: LogoHeight.clamp(_int(j['logo_max_height_mm'], 18)),
  );
}

/// The back end's `validation_failed` errors carry messages only (`details.fields.<field>: [text]`), no rule codes.
/// These are the texts the app tells apart (backend ClinicMembers and MemberController); anything else on a field
/// falls back to a message for that field.
abstract final class ClinicServerText {
  static const alreadyMember = 'هذا الشخص عضو في العيادة بالفعل.';
  static const phoneTaken = 'هذا الرقم مسجّل بحساب آخر';
  static const phoneInvalid = 'رقم الجوال غير صحيح.';
}
