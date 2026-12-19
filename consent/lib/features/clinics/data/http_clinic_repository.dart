import 'dart:typed_data';

import 'package:dio/dio.dart' show DioMediaType, FormData, MultipartFile;
import 'package:dl_core/api/api_client.dart';

import '../domain/clinic_models.dart';
import '../domain/clinic_repository.dart';
import 'clinic_mappers.dart';
import 'dc_api.dart';

/// docs/dental-consent-api.md §1–3 over the shared API client.
class HttpClinicRepository implements ClinicRepository {
  HttpClinicRepository(this._api);

  final ApiClient _api;

  String _clinic(String id) => '/dc/clinics/${Uri.encodeComponent(id)}';

  List<Json> _list(Object? data) => [for (final e in (data as List? ?? const []).cast<Map>()) e.cast<String, dynamic>()];

  @override
  Future<ClinicContext> context() async => ClinicMappers.context(await _api.get<Json>('/dc/me/context'));

  @override
  Future<Clinic> createClinic(ClinicDraft draft) async => ClinicMappers.clinic(await _api.post<Json>('/dc/clinics', body: draft.toJson()));

  @override
  Future<Clinic> clinic(String clinicId) async => ClinicMappers.clinic(await _api.get<Json>(_clinic(clinicId)));

  @override
  Future<Clinic> updateClinic(String clinicId, ClinicDraft draft) async =>
      ClinicMappers.clinic(await _api.patch<Json>(_clinic(clinicId), body: draft.toJson()));

  @override
  Future<List<ClinicMember>> members(String clinicId) async =>
      _list(await _api.get<Object?>('${_clinic(clinicId)}/members')).map(ClinicMappers.member).toList();

  @override
  Future<ClinicMember> addDoctor(String clinicId, {required String login, ClinicRole role = ClinicRole.doctor}) async =>
      ClinicMappers.member(await _api.post<Json>('${_clinic(clinicId)}/members', body: {'role': role.name, 'login': login.trim()}));

  @override
  Future<StaffInvite> inviteStaff(String clinicId, {required String name, required String phone}) async {
    final body = await _api.postBody('${_clinic(clinicId)}/members', body: {'role': 'staff', 'name': name.trim(), 'phone': phone.trim()}) ?? const {};
    final member = (body['data'] as Map).cast<String, dynamic>();
    // `{"data": Member, "access_code": "…"}`; tolerate the code inside `data` too.
    final code = body['access_code'] ?? member['access_code'];
    return StaffInvite(
      member: ClinicMappers.member(member),
      code: AccessCode(code: code as String, expiresAt: DateTime.tryParse('${body['expires_at'] ?? member['expires_at'] ?? ''}')),
    );
  }

  @override
  Future<ClinicMember> updateMember(String clinicId, String memberId, {ClinicRole? role, MemberStatus? status}) async => ClinicMappers.member(
    await _api.patch<Json>('${_clinic(clinicId)}/members/${Uri.encodeComponent(memberId)}', body: {'role': ?role?.name, 'status': ?status?.name}),
  );

  @override
  Future<void> removeMember(String clinicId, String memberId) => _api.delete('${_clinic(clinicId)}/members/${Uri.encodeComponent(memberId)}');

  @override
  Future<AccessCode> reissueAccessCode(String clinicId, String memberId) async {
    final body = await _api.postBody('${_clinic(clinicId)}/members/${Uri.encodeComponent(memberId)}/access-code') ?? const {};
    // `{access_code, expires_at}`, wrapped in `data` like every single resource or not.
    final data = body['data'] is Map ? (body['data'] as Map).cast<String, dynamic>() : body;
    return ClinicMappers.accessCode(data);
  }

  @override
  Future<List<StaffGrant>> grants(String clinicId) async => _list(await _api.get<Object?>('${_clinic(clinicId)}/grants')).map(ClinicMappers.grant).toList();

  @override
  Future<StaffGrant?> putGrant(String clinicId, {required String doctorUserId, required String staffUserId, required Set<StaffPermission> permissions}) async {
    final data = await _api.put<Json?>(
      '${_clinic(clinicId)}/grants',
      body: {'doctor_user_id': doctorUserId, 'staff_user_id': staffUserId, 'permissions': StaffPermission.codes(permissions)},
    );
    return data == null ? null : ClinicMappers.grant(data);
  }

  @override
  Future<ClinicBranding> branding(String clinicId) async => ClinicMappers.branding(await _api.get<Json>('${_clinic(clinicId)}/branding'));

  @override
  Future<ClinicLogo> uploadLogo(String clinicId, {required Uint8List bytes, required String filename, bool activate = false}) async {
    final file = MultipartFile.fromBytes(bytes, filename: filename, contentType: DioMediaType.parse(logoMime(filename)));
    final form = FormData.fromMap({'file': file, if (activate) 'activate': '1'});
    return ClinicMappers.logo(await _api.post<Json>('${_clinic(clinicId)}/branding/logo', body: form));
  }

  @override
  Future<ClinicBranding> updateBranding(String clinicId, {String? activeLogoId, int? logoMaxHeightMm}) async => ClinicMappers.branding(
    await _api.patch<Json>('${_clinic(clinicId)}/branding', body: {'active_logo_id': ?activeLogoId, 'logo_max_height_mm': ?logoMaxHeightMm}),
  );

  /// The type the API accepts for a logo file name (PNG, JPEG, WebP, SVG); the server checks the content itself.
  static String logoMime(String filename) => switch (filename.toLowerCase().split('.').last) {
    'png' => 'image/png',
    'jpg' || 'jpeg' => 'image/jpeg',
    'webp' => 'image/webp',
    'svg' => 'image/svg+xml',
    _ => 'application/octet-stream',
  };
}
