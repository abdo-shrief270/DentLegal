import 'package:dl_core/fake/fake_latency.dart';

import '../../auth/domain/auth_models.dart';
import '../../clinics/data/fake_clinic_store.dart';
import '../../clinics/domain/clinic_models.dart';
import '../domain/staff_activation_repository.dart';
import 'http_staff_activation_repository.dart';

/// Fake mode: a pending employee of [FakeClinicStore] (Reem, 551230088, code `RZ7K-4MPQ`, or anyone invited in this
/// run) activates with their current, unexpired code; the code then stops working.
class FakeStaffActivationRepository implements StaffActivationRepository {
  FakeStaffActivationRepository(this._store);

  final FakeClinicStore _store;

  @override
  Future<Session> activate({required String phone, required String accessCode, required String password}) async {
    await fakeLatency();
    if (!StaffPasswordRule.ok(password)) {
      throw FakeClinicStore.error('validation_failed', 422, {
        'fields': {
          'password': ['The password field must be at least 10 characters.'],
        },
      });
    }
    final user = _store.userByPhone(phone);
    final code = HttpStaffActivationRepository.normaliseCode(accessCode);
    final pending = user == null
        ? null
        : _store.memberships.where((m) {
            final c = _store.codes[m.id];
            return m.userId == user.id && m.status == MemberStatus.pending && c?.code == code && (c?.expiresAt?.isAfter(DateTime.now()) ?? true);
          }).firstOrNull;
    if (user == null || pending == null) throw FakeClinicStore.error('access_code_invalid', 422);
    pending.status = MemberStatus.active;
    _store.codes.remove(pending.id);
    return Session(phone: user.phone, role: SessionRole.clinicStaff, name: user.name);
  }
}
