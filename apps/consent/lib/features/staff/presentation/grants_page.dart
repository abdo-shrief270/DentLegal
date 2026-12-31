import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/async_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../clinics/domain/clinic_models.dart';
import '../../clinics/presentation/clinic_data_providers.dart';
import '../../clinics/presentation/clinic_providers.dart';
import '../../clinics/presentation/clinic_ui.dart';

/// What each employee may do for a doctor (`PUT …/grants`, contract §2). A doctor sets it for themselves; owners and
/// admins choose the doctor. Each switch saves at once; turning the last one off revokes the grant.
class GrantsPage extends ConsumerStatefulWidget {
  const GrantsPage({super.key, required this.clinicId});

  final String clinicId;

  @override
  ConsumerState<GrantsPage> createState() => _GrantsPageState();
}

class _GrantsPageState extends ConsumerState<GrantsPage> {
  String? _doctorId;

  /// Switches saved but not reloaded yet, by staff user id: the screen shows them at once.
  final _pending = <String, Set<StaffPermission>>{};

  Future<void> _toggle(String doctorId, String staffUserId, Set<StaffPermission> current, StaffPermission p, bool on) async {
    final next = {...current};
    on ? next.add(p) : next.remove(p);
    setState(() => _pending[staffUserId] = next);
    try {
      await ref.read(clinicRepositoryProvider).putGrant(widget.clinicId, doctorUserId: doctorId, staffUserId: staffUserId, permissions: next);
      ref.invalidate(clinicGrantsProvider(widget.clinicId));
      await ref.read(clinicGrantsProvider(widget.clinicId).future);
    } on Object catch (e) {
      if (mounted) showClinicError(context, e);
    } finally {
      if (mounted) setState(() => _pending.remove(staffUserId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final members = ref.watch(clinicMembersProvider(widget.clinicId));
    final grants = ref.watch(clinicGrantsProvider(widget.clinicId));
    final clinic = ref.watch(clinicDetailsProvider(widget.clinicId)).value;
    // A doctor's own user id: the context lists a doctor as their own only doctor.
    final me = ref.watch(clinicContextProvider).value?.access(widget.clinicId)?.doctors.firstOrNull?.id;
    final canManage = clinic?.myRole.canManage ?? false;

    final (m, g) = (members.value, grants.value);
    final AsyncValue<(List<ClinicMember>, List<StaffGrant>)> both = m != null && g != null
        ? AsyncData((m, g))
        : (members.hasError || grants.hasError)
        ? AsyncError(members.error ?? grants.error!, StackTrace.empty)
        : const AsyncLoading();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.staffGrantsTitle)),
      body: SafeArea(
        child: AsyncView(
          value: both,
          errorText: both.hasError ? clinicErrorText(l10n, both.error!) : '',
          retryText: l10n.retry,
          onRetry: () => ref
            ..invalidate(clinicMembersProvider(widget.clinicId))
            ..invalidate(clinicGrantsProvider(widget.clinicId)),
          builder: (data) {
            final (list, grantList) = data;
            final doctors = list.where((x) => x.role.actsAsDoctor && x.status == MemberStatus.active).toList();
            final staff = list.where((x) => x.role == ClinicRole.staff).toList();
            final doctorId = canManage ? (_doctorId ?? me ?? doctors.firstOrNull?.userId) : me;
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              children: [
                Text(canManage ? l10n.staffGrantsIntroManager : l10n.staffGrantsIntroDoctor, style: TextStyle(color: AppColors.muted, fontSize: 13)),
                const SizedBox(height: 12),
                if (canManage)
                  DropdownButtonFormField<String>(
                    key: const Key('grants-doctor'),
                    initialValue: doctors.any((d) => d.userId == doctorId) ? doctorId : null,
                    decoration: InputDecoration(labelText: l10n.staffGrantsDoctor, prefixIcon: const Icon(LucideIcons.stethoscope, size: 18)),
                    items: [for (final d in doctors) DropdownMenuItem(value: d.userId, child: Text(d.name))],
                    onChanged: (v) => setState(() => _doctorId = v),
                  ),
                const SizedBox(height: 8),
                if (staff.isEmpty || doctorId == null)
                  AppCard(
                    child: Text(l10n.staffGrantsNoStaff, style: TextStyle(color: AppColors.muted)),
                  )
                else
                  for (final s in staff) ...[
                    _EmployeeGrants(
                      employee: s,
                      permissions:
                          _pending[s.userId] ??
                          grantList.where((x) => x.doctorUserId == doctorId && x.staffUserId == s.userId).firstOrNull?.permissions ??
                          const <StaffPermission>{},
                      saving: _pending.containsKey(s.userId),
                      onChanged: (current, p, on) => _toggle(doctorId, s.userId, current, p, on),
                    ),
                    const SizedBox(height: 12),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _EmployeeGrants extends StatelessWidget {
  const _EmployeeGrants({required this.employee, required this.permissions, required this.saving, required this.onChanged});

  final ClinicMember employee;
  final Set<StaffPermission> permissions;
  final bool saving;
  final void Function(Set<StaffPermission> current, StaffPermission p, bool on) onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppCard(
      key: Key('grants-${employee.userId}'),
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: AppColors.bg2,
                  child: Icon(LucideIcons.userRound, size: 17, color: AppColors.ink2),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(employee.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                MemberBadges(role: employee.role, status: employee.status),
              ],
            ),
          ),
          const SizedBox(height: 4),
          for (final p in StaffPermission.values)
            SwitchListTile(
              key: Key('grant-${employee.userId}-${p.code}'),
              value: permissions.contains(p),
              onChanged: saving ? null : (on) => onChanged(permissions, p, on),
              secondary: Icon(p.icon, size: 20),
              title: Text(p.label(l10n), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
              subtitle: Text(p.hint(l10n), style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
            ),
        ],
      ),
    );
  }
}
