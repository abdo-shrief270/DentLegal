import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_config.dart';
import 'package:dl_core/api/api_providers.dart';
import 'package:dl_core/config/core_config.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../entitlement/presentation/entitlement_providers.dart';
import '../data/dc_api.dart';
import '../data/fake_clinic_repository.dart';
import '../data/fake_clinic_store.dart';
import '../data/http_clinic_repository.dart';
import '../domain/clinic_models.dart';
import '../domain/clinic_repository.dart';

part 'clinic_providers.g.dart';

/// The fake back end's clinic data (fake mode), kept for the whole run so changes stick between screens.
@Riverpod(keepAlive: true)
FakeClinicStore fakeClinicStore(Ref ref) => FakeClinicStore();

/// The shared API client with the selected clinic's headers on `/dc/*` (`X-Clinic-Id`, and `X-Doctor-Id` for an
/// employee). The interceptor goes on dl_core's one client, so every feature's `/dc/*` calls carry them; it is
/// installed when the clinic context first loads, right after sign-in, before any scoped call.
@Riverpod(keepAlive: true)
ApiClient dcApiClient(Ref ref) {
  final current = ref.watch(currentScopeHeadersProvider);
  return ref.watch(apiClientProvider)..installClinicScope(() => current.value);
}

/// The scope headers as [clinicScopeProvider] last computed them. A plain holder, because the API client can't
/// depend on the scope (the scope depends on the context, which is loaded with the client).
class ScopeHeadersHolder {
  ScopeHeaders? value;
}

@Riverpod(keepAlive: true)
ScopeHeadersHolder currentScopeHeaders(Ref ref) => ScopeHeadersHolder();

@Riverpod(keepAlive: true)
ClinicRepository clinicRepository(Ref ref) => ApiConfig.useRealApi
    ? HttpClinicRepository(ref.watch(dcApiClientProvider))
    : FakeClinicRepository(ref.watch(fakeClinicStoreProvider), () => ref.read(authControllerProvider)?.phone);

/// The clinic (and, for an employee, the doctor) chosen on this device.
typedef SelectedClinic = ({String? clinicId, String? doctorId});

/// Where [SelectedClinic] is kept: `consent.clinic_id` and `consent.doctor_id` on the device.
abstract interface class ClinicSelectionStore {
  Future<SelectedClinic> read();

  Future<void> write(SelectedClinic selection);
}

class PrefsClinicSelectionStore implements ClinicSelectionStore {
  PrefsClinicSelectionStore(this._config);

  final CoreConfig _config;

  @override
  Future<SelectedClinic> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (clinicId: prefs.getString(_config.key('clinic_id')), doctorId: prefs.getString(_config.key('doctor_id')));
    } on Object {
      return (clinicId: null, doctorId: null);
    }
  }

  @override
  Future<void> write(SelectedClinic selection) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final (key, value) in [('clinic_id', selection.clinicId), ('doctor_id', selection.doctorId)]) {
        value == null ? await prefs.remove(_config.key(key)) : await prefs.setString(_config.key(key), value);
      }
    } on Object {
      // No device storage (a blocked web storage): the choice holds until the app is closed.
    }
  }
}

/// For tests: the selection in memory.
class MemoryClinicSelectionStore implements ClinicSelectionStore {
  MemoryClinicSelectionStore({String? clinicId, String? doctorId}) : selection = (clinicId: clinicId, doctorId: doctorId);

  SelectedClinic selection;

  @override
  Future<SelectedClinic> read() async => selection;

  @override
  Future<void> write(SelectedClinic selection) async => this.selection = selection;
}

@Riverpod(keepAlive: true)
ClinicSelectionStore clinicSelectionStore(Ref ref) => PrefsClinicSelectionStore(ref.watch(coreConfigProvider));

@Riverpod(keepAlive: true)
class ClinicSelection extends _$ClinicSelection {
  @override
  Future<SelectedClinic> build() => ref.read(clinicSelectionStoreProvider).read();

  /// Chooses the clinic, and for an employee the doctor they act for (null: ask, unless there is only one).
  Future<void> select(String clinicId, {String? doctorId}) async {
    final next = (clinicId: clinicId, doctorId: doctorId);
    state = AsyncData(next);
    await ref.read(clinicSelectionStoreProvider).write(next);
  }
}

Duration? _noRetry(int retryCount, Object error) => null;

/// `GET /dc/me/context` once signed in and entitled; null before that. A failure stays an error until retried.
@Riverpod(keepAlive: true, retry: _noRetry)
Future<ClinicContext?> clinicContext(Ref ref) async {
  ref.watch(dcApiClientProvider);
  if (ref.watch(authControllerProvider) == null) return null;
  final entitlement = await ref.watch(entitlementProvider.future);
  if (entitlement?.entitled != true) return null;
  return ref.read(clinicRepositoryProvider).context();
}

/// Where the signed-in user works right now: the clinic, and the doctor whose work it is (the doctor themselves, or
/// the one an employee acts for).
class ClinicScope {
  const ClinicScope({required this.access, required this.doctor, required this.isStaff});

  final ClinicAccess access;

  /// Whom the user acts for: an employee's chosen doctor, or the dentist themselves. Null for a dentist whose
  /// membership here is admin-only (`/dc/me/context` lists no doctors): they manage the clinic but don't work on
  /// consents in it.
  final ContextDoctor? doctor;
  final bool isStaff;

  /// Patients and consents can be worked on in this clinic.
  bool get canWork => doctor != null;

  Clinic get clinic => access.clinic;

  ClinicRole get role => clinic.myRole;

  /// The `/dc/*` request headers: `X-Clinic-Id`, and `X-Doctor-Id` for an employee. None for an admin-only
  /// membership: the API refuses that clinic in `X-Clinic-Id` (`clinic_membership_required`).
  ScopeHeaders? get headers => doctor == null ? null : ScopeHeaders(clinicId: clinic.id, doctorId: isStaff ? doctor!.id : null);

  @override
  bool operator ==(Object other) => other is ClinicScope && other.access == access && other.doctor == doctor && other.isStaff == isStaff;

  @override
  int get hashCode => Object.hash(access, doctor, isStaff);
}

/// The saved choice if it is still valid, else the only clinic (or doctor) when there is just one; null: ask.
ClinicScope? resolveScope(ClinicContext context, SelectedClinic selection) {
  final access = context.access(selection.clinicId) ?? (context.clinics.length == 1 ? context.clinics.single : null);
  if (access == null) return null;
  // A dentist acts for themselves where the context lists them, and manages an admin-only clinic with no doctor.
  if (!context.isStaff) return ClinicScope(access: access, doctor: access.doctors.firstOrNull, isStaff: false);
  final doctor = access.doctors.where((d) => d.id == selection.doctorId).firstOrNull ?? (access.doctors.length == 1 ? access.doctors.single : null);
  if (doctor == null) return null;
  return ClinicScope(access: access, doctor: doctor, isStaff: context.isStaff);
}

/// The current [ClinicScope], or null while loading or until the user chooses.
@Riverpod(keepAlive: true)
ClinicScope? clinicScope(Ref ref) {
  final context = ref.watch(clinicContextProvider);
  final selection = ref.watch(clinicSelectionProvider).value;
  // A rebuild after a sign-in must not show the previous account's clinics.
  final value = context.isReloading ? null : context.value;
  final scope = value == null || selection == null ? null : resolveScope(value, selection);
  ref.read(currentScopeHeadersProvider).value = scope?.headers;
  return scope;
}

/// What the router needs to know after the entitlement check.
enum ClinicGate {
  /// Loading the context or the saved choice.
  checking,

  /// The context could not be loaded (retry).
  failed,

  /// No clinic yet: a doctor creates their first one.
  none,

  /// Several clinics (or doctors, for an employee) and no valid choice yet.
  choose,
  ready,
}

@Riverpod(keepAlive: true)
ClinicGate clinicGate(Ref ref) {
  final context = ref.watch(clinicContextProvider);
  final selection = ref.watch(clinicSelectionProvider);
  if (context.hasError && !context.isLoading) return ClinicGate.failed;
  final value = context.isReloading ? null : context.value;
  if (value == null || !selection.hasValue) return ClinicGate.checking;
  if (value.clinics.isEmpty) return ClinicGate.none;
  return ref.watch(clinicScopeProvider) == null ? ClinicGate.choose : ClinicGate.ready;
}
