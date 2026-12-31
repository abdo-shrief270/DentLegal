import 'dart:io' show Platform;

import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_config.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../auth/data/http_auth_repository.dart';
import '../../auth/domain/auth_models.dart';
import '../domain/staff_activation_repository.dart';

/// `POST /dc/staff/activate` `{phone, access_code, password, password_confirmation, device}` → the `/auth/login` shape,
/// `{data: {token, needs_profile: false, user: Me}}`, with a `clinic_staff` token.
class HttpStaffActivationRepository implements StaffActivationRepository {
  HttpStaffActivationRepository(this._api, this._tokens, {String? platform}) : _platform = platform ?? (kIsWeb ? 'web' : (Platform.isIOS ? 'ios' : 'android'));

  final ApiClient _api;
  final TokenStore _tokens;
  final String _platform;

  @override
  Future<Session> activate({required String phone, required String accessCode, required String password}) async {
    final data = await _api.post<Json>(
      '/dc/staff/activate',
      body: {
        'phone': phone.trim(),
        'access_code': normaliseCode(accessCode),
        'password': password,
        'password_confirmation': password,
        'device': {'platform': _platform, 'app_version': ApiConfig.appVersion},
      },
    );
    await _tokens.write(data['token'] as String);
    final session = HttpAuthRepository.sessionFromMe(data['user'] as Json);
    // The activation always issues a `clinic_staff` token, whatever the user payload says.
    return session.copyWith(role: SessionRole.clinicStaff);
  }

  /// «rz7k 4mpq», «RZ7K4MPQ» → «RZ7K-4MPQ».
  static String normaliseCode(String input) {
    final raw = input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    return raw.length == 8 ? '${raw.substring(0, 4)}-${raw.substring(4)}' : input.trim().toUpperCase();
  }
}
