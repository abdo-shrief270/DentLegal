import 'dart:io' show Platform;

import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_config.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../domain/auth_models.dart';
import '../domain/auth_repository.dart';

/// Sign-in with the DentLegal account against the shared Laravel API: the same `POST /auth/login` as the DentLegal
/// app's `HttpAuthRepository`, with the same request and response mapping. Session restore and sign-out use the
/// consent routes `GET /dc/me` and `POST /dc/auth/logout`, which accept dentist and clinic employee tokens alike
/// (`/me` and `/auth/logout` are dentist-only).
class HttpAuthRepository implements AuthRepository {
  HttpAuthRepository(this._api, this._tokens, {String? platform}) : _platform = platform ?? (kIsWeb ? 'web' : (Platform.isIOS ? 'ios' : 'android'));

  final ApiClient _api;
  final TokenStore _tokens;
  final String _platform;

  /// Error codes that mean "the account exists but is not usable yet"; the API may send any of them.
  static const _notActiveCodes = {'account_not_active', 'account_inactive', 'account_disabled', 'activation_required'};

  @override
  Future<Session> login(String login, String password) async {
    final Json data;
    try {
      data = await _api.post<Json>('/auth/login', body: {'login': login.trim(), 'password': password, 'device': _device});
    } on ApiError catch (e) {
      throw AuthException(_notActiveCodes.contains(e.code) ? AuthException.accountNotActive : e.code);
    }
    await _tokens.write(data['token'] as String);
    final session = sessionFromMe(data['user'] as Json);
    if (session.needsProfile) {
      // Activated but the first-time set-up (the profile) is not done: that happens in DentLegal, not here.
      await logout();
      throw const AuthException(AuthException.accountNotActive);
    }
    return session;
  }

  Json get _device => {'platform': _platform, 'app_version': ApiConfig.appVersion};

  static const mePath = '/dc/me';
  static const logoutPath = '/dc/auth/logout';

  @override
  Future<void> logout() async {
    try {
      await _api.post<Object?>(logoutPath);
    } catch (_) {
      // Signing out locally must work offline or on any server error too.
    } finally {
      await _tokens.clear();
    }
  }

  @override
  Future<Session?> restore() async {
    if (await _tokens.read() == null) return null;
    try {
      final session = sessionFromMe(await _api.get<Json>(mePath));
      if (session.needsProfile) {
        await _tokens.clear();
        return null;
      }
      return session;
    } on ApiError catch (e) {
      if (e.status == 401 || e.status == 403) await _tokens.clear();
      return null; // offline at start: the sign-in screen, with the token kept for the next start
    }
  }

  /// `GET /dc/me` (MeResource, the same body as `GET /me`) → the session, exactly as the DentLegal app maps it. No completed profile → `profile: null`.
  /// A `clinic_staff` user (an employee activated with a clinic's access code) has no profile and doesn't need one.
  static Session sessionFromMe(Json me) {
    final profile = me['profile'] as Json?;
    final needsProfile = me['needs_profile'] as bool? ?? profile == null;
    return Session(
      role: me['role'] == 'clinic_staff' ? SessionRole.clinicStaff : SessionRole.dentist,
      name: me['name'] as String?,
      phone: (me['phone'] as String? ?? '').replaceFirst('+966', ''),
      profile: needsProfile || profile == null
          ? null
          : DoctorProfile(
              name: me['name'] as String? ?? '',
              specialty: profile['specialty'] as String? ?? '',
              city: profile['city'] as String? ?? '',
              facility: profile['facility_name'] as String? ?? '',
              licenseNo: profile['scfhs_license_no'] as String?,
            ),
    );
  }
}
