import 'dart:typed_data';

import 'package:freezed_annotation/freezed_annotation.dart';

part 'clinic_models.freezed.dart';

/// A membership role in a clinic (docs/dental-consent-api.md §1–2).
enum ClinicRole {
  owner,
  admin,
  doctor,
  staff;

  static ClinicRole parse(Object? value) => ClinicRole.values.firstWhere((r) => r.name == value, orElse: () => ClinicRole.staff);

  /// Clinic details, the logo and the members: owners and admins only.
  bool get canManage => this == owner || this == admin;

  /// Owners and admins are doctors too (only dentists hold those roles); `staff` are employees.
  bool get isDoctor => this != staff;

  /// Works on consents as a doctor in this clinic (the API's `actsAsDoctor`): owners, admins and doctors (an admin is
  /// always a dentist account), never employees.
  bool get actsAsDoctor => this != staff;
}

enum MemberStatus {
  active,
  suspended,

  /// An employee invited with an access code that hasn't been used yet.
  pending;

  static MemberStatus parse(Object? value) => MemberStatus.values.firstWhere((s) => s.name == value, orElse: () => MemberStatus.active);
}

/// What a doctor lets an employee do on their work (`staff_grants`, contract §2), in the order the screens list them.
enum StaffPermission {
  patientsManage('patients.manage'),
  consentsPrepare('consents.prepare'),
  consentsSignSession('consents.sign_session'),
  consentsView('consents.view'),
  consentsDownload('consents.download');

  const StaffPermission(this.code);

  /// The API's name, e.g. `consents.prepare`.
  final String code;

  static StaffPermission? parse(Object? code) => values.where((p) => p.code == code).firstOrNull;

  /// The API's codes → permissions, unknown codes dropped, in [values] order.
  static Set<StaffPermission> parseAll(Iterable<Object?> codes) => {
    for (final p in values)
      if (codes.contains(p.code)) p,
  };

  /// Permissions → the API's codes, in [values] order.
  static List<String> codes(Iterable<StaffPermission> permissions) => [
    for (final p in values)
      if (permissions.contains(p)) p.code,
  ];
}

/// A clinic logo (`consent_files` of kind `logo`). [url] is a signed link valid for five minutes. In fake mode
/// [bytes] holds an uploaded file and [url] starts with `fake:` for the built-in sample logos.
@freezed
abstract class ClinicLogo with _$ClinicLogo {
  const factory ClinicLogo({
    required String id,
    required String url,
    required int widthPx,
    required int heightPx,
    String? originalMime,
    DateTime? createdAt,
    Uint8List? bytes,
  }) = _ClinicLogo;

  const ClinicLogo._();

  double get aspectRatio => heightPx <= 0 ? 1 : widthPx / heightPx;
}

@freezed
abstract class Clinic with _$Clinic {
  const factory Clinic({
    required String id,
    required String nameAr,
    String? nameEn,
    String? city,
    String? address,
    String? phone,
    String? licenceNo,
    @Default('active') String status,
    @Default(false) bool isDemo,
    @Default(18) int logoMaxHeightMm,
    ClinicLogo? activeLogo,
    @Default(ClinicRole.staff) ClinicRole myRole,
    DateTime? createdAt,
  }) = _Clinic;

  const Clinic._();

  /// The name in the app's language, falling back to Arabic.
  String name(String languageCode) => languageCode == 'en' && (nameEn?.trim().isNotEmpty ?? false) ? nameEn! : nameAr;
}

/// The editable clinic fields (POST and PATCH `/dc/clinics`). Blank fields are sent as null, which clears them.
@freezed
abstract class ClinicDraft with _$ClinicDraft {
  const factory ClinicDraft({required String nameAr, String? nameEn, String? city, String? address, String? phone, String? licenceNo}) = _ClinicDraft;

  const ClinicDraft._();

  factory ClinicDraft.of(Clinic c) => ClinicDraft(nameAr: c.nameAr, nameEn: c.nameEn, city: c.city, address: c.address, phone: c.phone, licenceNo: c.licenceNo);

  Map<String, Object?> toJson() {
    String? clean(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
    return {
      'name_ar': nameAr.trim(),
      'name_en': clean(nameEn),
      'city': clean(city),
      'address': clean(address),
      'phone': clean(phone),
      'licence_no': clean(licenceNo),
    };
  }
}

/// A doctor an employee may act for in a clinic (from `GET /dc/me/context`). For a doctor, just themselves.
@freezed
abstract class ContextDoctor with _$ContextDoctor {
  const factory ContextDoctor({required String id, required String name, @Default(<StaffPermission>{}) Set<StaffPermission> permissions}) = _ContextDoctor;
}

/// One clinic the caller belongs to, with the doctors they may act for there.
@freezed
abstract class ClinicAccess with _$ClinicAccess {
  const factory ClinicAccess({required Clinic clinic, @Default(<ContextDoctor>[]) List<ContextDoctor> doctors}) = _ClinicAccess;
}

/// `GET /dc/me/context`: who the caller is and where they work.
@freezed
abstract class ClinicContext with _$ClinicContext {
  const factory ClinicContext({required bool isStaff, @Default(<ClinicAccess>[]) List<ClinicAccess> clinics}) = _ClinicContext;

  const ClinicContext._();

  ClinicAccess? access(String? clinicId) => clinics.where((a) => a.clinic.id == clinicId).firstOrNull;
}

@freezed
abstract class ClinicMember with _$ClinicMember {
  const factory ClinicMember({
    required String id,
    required String userId,
    required String name,
    String? phoneLast4,
    String? email,
    required ClinicRole role,
    required MemberStatus status,
    String? invitedBy,
    DateTime? createdAt,
  }) = _ClinicMember;
}

/// A one-time access code for an employee: shown once, valid 72 hours.
@freezed
abstract class AccessCode with _$AccessCode {
  const factory AccessCode({required String code, DateTime? expiresAt}) = _AccessCode;
}

/// `POST …/members` for an employee: the new membership and its access code.
@freezed
abstract class StaffInvite with _$StaffInvite {
  const factory StaffInvite({required ClinicMember member, required AccessCode code}) = _StaffInvite;
}

@freezed
abstract class StaffGrant with _$StaffGrant {
  const factory StaffGrant({
    required String id,
    required String doctorUserId,
    required String staffUserId,
    required Set<StaffPermission> permissions,
    String? grantedBy,
    DateTime? createdAt,
  }) = _StaffGrant;
}

@freezed
abstract class ClinicBranding with _$ClinicBranding {
  const factory ClinicBranding({@Default(<ClinicLogo>[]) List<ClinicLogo> logos, String? activeLogoId, @Default(18) int logoMaxHeightMm}) = _ClinicBranding;

  const ClinicBranding._();

  ClinicLogo? get activeLogo => logos.where((l) => l.id == activeLogoId).firstOrNull;
}

/// The logo display height on the consent's first page, in millimetres (contract §1).
abstract final class LogoHeight {
  static const min = 12;
  static const max = 30;

  static int clamp(num mm) => mm.round().clamp(min, max);
}
