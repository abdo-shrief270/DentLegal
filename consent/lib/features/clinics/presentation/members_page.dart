import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/async_view.dart';
import 'package:dl_core/widgets/section_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../staff/presentation/access_code_sheet.dart';
import '../domain/clinic_models.dart';
import 'clinic_data_providers.dart';
import 'clinic_details_page.dart' show ReadOnlyNotice;
import 'clinic_providers.dart';
import 'clinic_ui.dart';

enum _MemberAction { makeAdmin, makeDoctor, suspend, reactivate, reissueCode, remove }

/// The clinic's doctors and employees. Owners and admins add doctors (an existing DentLegal account, by phone or
/// email), invite employees (a one-time access code), re-issue codes, suspend and remove; doctors see the list.
class MembersPage extends ConsumerStatefulWidget {
  const MembersPage({super.key, required this.clinicId});

  final String clinicId;

  @override
  ConsumerState<MembersPage> createState() => _MembersPageState();
}

class _MembersPageState extends ConsumerState<MembersPage> {
  void _reload() {
    ref
      ..invalidate(clinicMembersProvider(widget.clinicId))
      ..invalidate(clinicGrantsProvider(widget.clinicId));
  }

  Future<T?> _run<T>(Future<T> Function() call) async {
    try {
      final result = await call();
      _reload();
      return result;
    } on Object catch (e) {
      if (mounted) showClinicError(context, e);
      return null;
    }
  }

  String get _clinicName {
    final lang = Localizations.localeOf(context).languageCode;
    return ref.read(clinicDetailsProvider(widget.clinicId)).value?.name(lang) ?? '';
  }

  Future<void> _onAction(ClinicMember m, _MemberAction action) async {
    final l10n = AppLocalizations.of(context);
    final repo = ref.read(clinicRepositoryProvider);
    switch (action) {
      case _MemberAction.makeAdmin:
        await _run(() => repo.updateMember(widget.clinicId, m.id, role: ClinicRole.admin));
      case _MemberAction.makeDoctor:
        await _run(() => repo.updateMember(widget.clinicId, m.id, role: ClinicRole.doctor));
      case _MemberAction.suspend:
        await _run(() => repo.updateMember(widget.clinicId, m.id, status: MemberStatus.suspended));
      case _MemberAction.reactivate:
        await _run(() => repo.updateMember(widget.clinicId, m.id, status: MemberStatus.active));
      case _MemberAction.reissueCode:
        final ok = await _confirm(l10n.staffReissueTitle, l10n.staffReissueBody(m.name), l10n.staffReissueConfirm);
        if (!ok) return;
        final code = await _run(() => repo.reissueAccessCode(widget.clinicId, m.id));
        if (code != null && mounted) await showAccessCodeSheet(context, employeeName: m.name, clinicName: _clinicName, code: code);
      case _MemberAction.remove:
        final ok = await _confirm(l10n.clinicMemberRemoveTitle, l10n.clinicMemberRemoveBody(m.name), l10n.clinicMemberRemove, destructive: true);
        if (!ok) return;
        final done = await _run(() async {
          await repo.removeMember(widget.clinicId, m.id);
          return true;
        });
        if (done == true && mounted) showClinicMessage(context, l10n.clinicMemberRemoved(m.name));
    }
  }

  Future<bool> _confirm(String title, String body, String confirm, {bool destructive = false}) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: Text(l10n.clinicCancel)),
          TextButton(
            key: const Key('confirm-ok'),
            onPressed: () => Navigator.of(d).pop(true),
            child: Text(confirm, style: destructive ? TextStyle(color: AppColors.red600) : null),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context);
    final kind = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('members-add-doctor'),
              leading: const Icon(LucideIcons.stethoscope),
              title: Text(l10n.clinicMemberAddDoctor),
              subtitle: Text(l10n.clinicMemberAddDoctorHint),
              onTap: () => Navigator.of(s).pop('doctor'),
            ),
            ListTile(
              key: const Key('members-invite-staff'),
              leading: const Icon(LucideIcons.userPlus),
              title: Text(l10n.staffInvite),
              subtitle: Text(l10n.staffInviteHint),
              onTap: () => Navigator.of(s).pop('staff'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || kind == null) return;
    if (kind == 'doctor') {
      final added = await showModalBottomSheet<ClinicMember>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _AddDoctorSheet(clinicId: widget.clinicId),
      );
      if (added != null && mounted) {
        _reload();
        showClinicMessage(context, l10n.clinicMemberAdded(added.name));
      }
    } else {
      final invite = await showModalBottomSheet<StaffInvite>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _InviteStaffSheet(clinicId: widget.clinicId),
      );
      if (invite != null && mounted) {
        _reload();
        await showAccessCodeSheet(context, employeeName: invite.member.name, clinicName: _clinicName, code: invite.code);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final members = ref.watch(clinicMembersProvider(widget.clinicId));
    final canManage = ref.watch(clinicDetailsProvider(widget.clinicId)).value?.myRole.canManage ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.clinicMembersTitle)),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              key: const Key('members-add'),
              onPressed: _add,
              icon: const Icon(LucideIcons.userPlus),
              label: Text(l10n.clinicMemberAdd),
            )
          : null,
      body: SafeArea(
        child: AsyncView(
          value: keepData(members),
          errorText: members.hasError ? clinicErrorText(l10n, members.error!) : '',
          retryText: l10n.retry,
          onRetry: _reload,
          builder: (list) {
            final doctors = list.where((m) => m.role.isDoctor).toList();
            final staff = list.where((m) => !m.role.isDoctor).toList();
            Widget tile(ClinicMember m) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _MemberTile(member: m, onAction: canManage ? (a) => _onAction(m, a) : null),
            );
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 96),
              children: [
                if (!canManage) ...[const SizedBox(height: 8), ReadOnlyNotice(text: l10n.clinicMembersReadOnly)],
                SectionTitle(l10n.clinicMembersDoctors, icon: LucideIcons.stethoscope),
                ...doctors.map(tile),
                SectionTitle(l10n.clinicMembersStaff, icon: LucideIcons.users),
                if (staff.isEmpty) Text(l10n.clinicMembersNoStaff, style: TextStyle(color: AppColors.muted)),
                ...staff.map(tile),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.member, this.onAction});

  final ClinicMember member;
  final ValueChanged<_MemberAction>? onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final m = member;
    final contact = [if (m.phoneLast4 != null) ltr('•••• ${m.phoneLast4}'), if (m.email != null) ltr(m.email!)].join('  ·  ');
    final isStaff = m.role == ClinicRole.staff;
    return AppCard(
      key: Key('member-${m.id}'),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: isStaff ? AppColors.bg2 : BrandColors.soft,
            child: Icon(isStaff ? LucideIcons.userRound : LucideIcons.stethoscope, size: 19, color: isStaff ? AppColors.ink2 : BrandColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                if (contact.isNotEmpty) Text(contact, style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
                const SizedBox(height: 6),
                MemberBadges(role: m.role, status: m.status),
              ],
            ),
          ),
          if (onAction != null)
            PopupMenuButton<_MemberAction>(
              key: Key('member-menu-${m.id}'),
              tooltip: l10n.clinicMemberActions,
              icon: const Icon(LucideIcons.ellipsisVertical),
              onSelected: onAction,
              itemBuilder: (_) => [
                if (m.role == ClinicRole.doctor) PopupMenuItem(value: _MemberAction.makeAdmin, child: Text(l10n.clinicMemberMakeAdmin)),
                if (m.role == ClinicRole.admin) PopupMenuItem(value: _MemberAction.makeDoctor, child: Text(l10n.clinicMemberMakeDoctor)),
                if (isStaff) PopupMenuItem(key: const Key('member-action-reissue'), value: _MemberAction.reissueCode, child: Text(l10n.staffReissue)),
                if (m.status == MemberStatus.active)
                  PopupMenuItem(key: const Key('member-action-suspend'), value: _MemberAction.suspend, child: Text(l10n.clinicMemberSuspend)),
                if (m.status == MemberStatus.suspended) PopupMenuItem(value: _MemberAction.reactivate, child: Text(l10n.clinicMemberReactivate)),
                PopupMenuItem(
                  key: const Key('member-action-remove'),
                  value: _MemberAction.remove,
                  child: Text(l10n.clinicMemberRemove, style: TextStyle(color: AppColors.red600)),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Sheet chrome shared by the add and invite forms.
class _FormSheet extends StatelessWidget {
  const _FormSheet({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 22, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    ),
  );
}

class _AddDoctorSheet extends ConsumerStatefulWidget {
  const _AddDoctorSheet({required this.clinicId});

  final String clinicId;

  @override
  ConsumerState<_AddDoctorSheet> createState() => _AddDoctorSheetState();
}

class _AddDoctorSheetState extends ConsumerState<_AddDoctorSheet> {
  final _form = GlobalKey<FormState>();
  final _login = TextEditingController();
  ClinicRole _role = ClinicRole.doctor;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _login.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final member = await ref.read(clinicRepositoryProvider).addDoctor(widget.clinicId, login: _login.text, role: _role);
      if (mounted) Navigator.of(context).pop(member);
    } on Object catch (e) {
      if (mounted) setState(() => _error = clinicErrorText(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Form(
      key: _form,
      child: _FormSheet(
        title: l10n.clinicMemberAddDoctor,
        children: [
          Text(l10n.clinicMemberAddDoctorBody, style: TextStyle(color: AppColors.muted, fontSize: 13)),
          const SizedBox(height: 14),
          TextFormField(
            key: const Key('add-doctor-login'),
            controller: _login,
            autofocus: true,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.emailAddress,
            validator: (v) => (v == null || v.trim().isEmpty) ? l10n.signInFieldRequired : null,
            decoration: InputDecoration(labelText: l10n.signInIdentifierLabel, hintText: '05X XXX XXXX'),
          ),
          const SizedBox(height: 12),
          SegmentedButton<ClinicRole>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: ClinicRole.doctor, label: Text(l10n.clinicRoleDoctor)),
              ButtonSegment(value: ClinicRole.admin, label: Text(l10n.clinicRoleAdmin)),
            ],
            selected: {_role},
            onSelectionChanged: (s) => setState(() => _role = s.single),
          ),
          const SizedBox(height: 6),
          Text(l10n.clinicRoleAdminHint, style: TextStyle(color: AppColors.faint, fontSize: 12)),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: TextStyle(color: AppColors.red600, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('add-doctor-submit'),
            onPressed: _busy ? null : _submit,
            child: _busy ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(l10n.clinicMemberAdd),
          ),
        ],
      ),
    );
  }
}

class _InviteStaffSheet extends ConsumerStatefulWidget {
  const _InviteStaffSheet({required this.clinicId});

  final String clinicId;

  @override
  ConsumerState<_InviteStaffSheet> createState() => _InviteStaffSheetState();
}

class _InviteStaffSheetState extends ConsumerState<_InviteStaffSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final invite = await ref.read(clinicRepositoryProvider).inviteStaff(widget.clinicId, name: _name.text, phone: _phone.text);
      if (mounted) Navigator.of(context).pop(invite);
    } on Object catch (e) {
      if (mounted) setState(() => _error = clinicErrorText(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String? required(String? v) => (v == null || v.trim().isEmpty) ? l10n.signInFieldRequired : null;
    return Form(
      key: _form,
      child: _FormSheet(
        title: l10n.staffInvite,
        children: [
          Text(l10n.staffInviteBody, style: TextStyle(color: AppColors.muted, fontSize: 13)),
          const SizedBox(height: 14),
          TextFormField(
            key: const Key('invite-staff-name'),
            controller: _name,
            autofocus: true,
            validator: required,
            decoration: InputDecoration(labelText: l10n.staffFieldName),
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('invite-staff-phone'),
            controller: _phone,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.phone,
            validator: required,
            decoration: InputDecoration(labelText: l10n.staffFieldPhone, hintText: '05X XXX XXXX'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: TextStyle(color: AppColors.red600, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('invite-staff-submit'),
            onPressed: _busy ? null : _submit,
            child: _busy ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(l10n.staffInviteSubmit),
          ),
        ],
      ),
    );
  }
}
