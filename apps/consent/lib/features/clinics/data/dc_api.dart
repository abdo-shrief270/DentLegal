import 'package:dio/dio.dart';
import 'package:dl_core/api/api_client.dart';

/// The clinic and doctor a request acts in (docs/dental-consent-api.md, conventions): `X-Clinic-Id` always, and
/// `X-Doctor-Id` when an employee acts for a doctor.
class ScopeHeaders {
  const ScopeHeaders({required this.clinicId, this.doctorId});

  final String clinicId;

  /// Only for employees (`clinic_staff`); a doctor always acts for themselves.
  final String? doctorId;
}

/// Adds the selected clinic (and, for employees, the doctor) to every `/dc/*` request, except the routes that come
/// before a clinic is chosen: the entitlement check, the caller's context and the public employee activation.
class ClinicScopeInterceptor extends Interceptor {
  ClinicScopeInterceptor(this.scope);

  /// Read on every request, so switching clinic applies to the next call.
  final ScopeHeaders? Function() scope;

  static const clinicHeader = 'X-Clinic-Id';
  static const doctorHeader = 'X-Doctor-Id';
  static const _unscoped = {'/dc/entitlement', '/dc/me', '/dc/me/context', '/dc/auth/logout', '/dc/staff/activate'};

  static bool appliesTo(String path) {
    final p = path.split('?').first;
    return p.startsWith('/dc/') && !_unscoped.contains(p);
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    ScopeHeaders? s;
    try {
      s = appliesTo(options.path) ? scope() : null;
    } on Object {
      // No scope yet (still loading): the request goes without, and the API answers as the contract says.
    }
    if (s != null) {
      options.headers[clinicHeader] = s.clinicId;
      if (s.doctorId case final doctor?) options.headers[doctorHeader] = doctor;
    }
    handler.next(options);
  }
}

/// dl_core's [ApiClient] has GET, POST, PUT and DELETE, and unwraps `data` from POST answers. Two contract routes
/// need more: PATCH, and POSTs whose answer carries a field next to `data` (the employee invite's `access_code`).
/// Both go through [ApiClient.post], so they keep the client's error mapping and 401 handling, with marker headers
/// that this interceptor turns into the real method, and into a body re-wrapped as `{"data": <whole body>}`.
class DcRequestInterceptor extends Interceptor {
  static const methodHeader = 'X-Consent-Method';
  static const wholeBodyHeader = 'X-Consent-Whole-Body';
  static const _wholeBody = 'consent.whole_body';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final method = options.headers.remove(methodHeader);
    if (method is String) options.method = method;
    if (options.headers.remove(wholeBodyHeader) != null) options.extra[_wholeBody] = true;
    handler.next(options);
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    if (response.requestOptions.extra[_wholeBody] == true) response.data = {'data': response.data};
    handler.next(response);
  }
}

extension DcApi on ApiClient {
  /// Adds [ClinicScopeInterceptor] (once) to this client, reading the current scope on every request.
  void installClinicScope(ScopeHeaders? Function() scope) {
    if (!dio.interceptors.any((i) => i is ClinicScopeInterceptor)) dio.interceptors.add(ClinicScopeInterceptor(scope));
    ensureDcInterceptor();
  }

  /// Adds [DcRequestInterceptor] once.
  void ensureDcInterceptor() {
    if (!dio.interceptors.any((i) => i is DcRequestInterceptor)) dio.interceptors.add(DcRequestInterceptor());
  }

  /// PATCH and unwrap `data`.
  Future<T> patch<T>(String path, {Object? body}) {
    ensureDcInterceptor();
    return post<T>(path, body: body, headers: {DcRequestInterceptor.methodHeader: 'PATCH'});
  }

  /// POST and return the whole body (`{"data": …, "access_code": …}`), not just `data`. Null for an empty answer.
  Future<Json?> postBody(String path, {Object? body}) async {
    ensureDcInterceptor();
    final whole = await post<Object?>(path, body: body, headers: {DcRequestInterceptor.wholeBodyHeader: '1'});
    return whole is Map ? whole.cast<String, dynamic>() : null;
  }
}
