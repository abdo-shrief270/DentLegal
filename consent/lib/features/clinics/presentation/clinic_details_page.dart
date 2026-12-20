import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/async_view.dart';
import 'package:dl_core/widgets/section_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/clinic_models.dart';
import 'clinic_data_providers.dart';
import 'clinic_form.dart';
import 'clinic_providers.dart';
import 'clinic_routes.dart';
import 'clinic_ui.dart';

/// A clinic's details, editable by its owners and admins, and the way to its logo, members and grants.
class ClinicDetailsPage extends ConsumerStatefulWidget {
  const ClinicDetailsPage({super.key, required this.clinicId});

  final String clinicId;

  @override
  ConsumerState<ClinicDetailsPage> createState() => _ClinicDetailsPageState();
}

class _ClinicDetailsPageState extends ConsumerState<ClinicDetailsPage> {
  bool _editing = false;
  bool _busy = false;

  Future<void> _save(ClinicDraft draft) async {
    setState(() => _busy = true);
    try {
      await ref.read(clinicRepositoryProvider).updateClinic(widget.clinicId, draft);
      refreshClinic(ref, widget.clinicId);
      if (!mounted) return;
      setState(() => _editing = false);
      showClinicMessage(context, AppLocalizations.of(context).clinicSaved);
    } on Object catch (e) {
      if (mounted) showClinicError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(clinicDetailsProvider(widget.clinicId));
    final canManage = value.value?.myRole.canManage ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.clinicDetailsTitle),
        actions: [
          if (canManage && !_editing)
            IconButton(
              key: const Key('clinic-edit'),
              tooltip: l10n.clinicEdit,
              onPressed: () => setState(() => _editing = true),
              icon: const Icon(LucideIcons.pencil),
            ),
          if (_editing) IconButton(tooltip: l10n.clinicCancel, onPressed: () => setState(() => _editing = false), icon: const Icon(LucideIcons.x)),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: AsyncView(
          value: keepData(value),
          errorText: value.hasError ? clinicErrorText(l10n, value.error!) : '',
          retryText: l10n.retry,
          onRetry: () => ref.invalidate(clinicDetailsProvider(widget.clinicId)),
          builder: (clinic) => ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            children: _editing
                ? [ClinicForm(initial: ClinicDraft.of(clinic), submitLabel: l10n.clinicSave, busy: _busy, onSubmit: _save)]
                : _view(context, clinic),
          ),
        ),
      ),
    );
  }

  List<Widget> _view(BuildContext context, Clinic clinic) {
    final l10n = AppLocalizations.of(context);
    final role = clinic.myRole;
    Widget row(IconData icon, String label, String? value, {bool ltrValue = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.muted),
          const SizedBox(width: 10),
          SizedBox(
            width: 96,
            child: Text(label, style: TextStyle(color: AppColors.muted, fontSize: 13)),
          ),
          Expanded(child: Text(value == null || value.isEmpty ? '—' : (ltrValue ? ltr(value) : value))),
        ],
      ),
    );
    return [
      AppCard(
        child: Row(
          children: [
            Container(
              width: 64,
              height: 64,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.line),
              ),
              child: clinic.activeLogo == null ? Icon(LucideIcons.building2, color: BrandColors.primary) : ClinicLogoImage(logo: clinic.activeLogo!),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(clinic.nameAr, style: Theme.of(context).textTheme.titleMedium),
                  if (clinic.nameEn != null)
                    Text(
                      clinic.nameEn!,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(color: AppColors.muted),
                    ),
                  const SizedBox(height: 6),
                  MemberBadges(role: role),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      AppCard(
        child: Column(
          children: [
            row(LucideIcons.mapPin, l10n.clinicFieldCity, clinic.city),
            row(LucideIcons.map, l10n.clinicFieldAddress, clinic.address),
            row(LucideIcons.phone, l10n.clinicFieldPhone, clinic.phone, ltrValue: true),
            row(LucideIcons.badgeCheck, l10n.clinicFieldLicence, clinic.licenceNo, ltrValue: true),
          ],
        ),
      ),
      if (!role.canManage) ...[const SizedBox(height: 12), ReadOnlyNotice(text: l10n.clinicReadOnly)],
      SectionTitle(l10n.clinicManageSection, icon: LucideIcons.settings2),
      ClinicLinkTile(
        key: const Key('clinic-link-branding'),
        icon: LucideIcons.image,
        title: l10n.brandingTitle,
        subtitle: l10n.brandingHint,
        onTap: () => context.push(ClinicLocations.branding(clinic.id)),
      ),
      if (role.isDoctor) ...[
        const SizedBox(height: 10),
        ClinicLinkTile(
          key: const Key('clinic-link-members'),
          icon: LucideIcons.users,
          title: l10n.clinicMembersTitle,
          subtitle: l10n.clinicMembersHint,
          onTap: () => context.push(ClinicLocations.members(clinic.id)),
        ),
        const SizedBox(height: 10),
        ClinicLinkTile(
          key: const Key('clinic-link-grants'),
          icon: LucideIcons.keyRound,
          title: l10n.staffGrantsTitle,
          subtitle: l10n.staffGrantsHint,
          onTap: () => context.push(ClinicLocations.grants(clinic.id)),
        ),
      ],
    ];
  }
}

class ClinicLinkTile extends StatelessWidget {
  const ClinicLinkTile({super.key, required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;

  /// Null shows the tile as plain information, without the arrow.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    child: AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: BrandColors.soft, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: BrandColors.primary, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(subtitle, style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ],
            ),
          ),
          if (onTap != null) Icon(Directionality.of(context) == TextDirection.rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight, color: AppColors.faint),
        ],
      ),
    ),
  );
}

class ReadOnlyNotice extends StatelessWidget {
  const ReadOnlyNotice({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('clinic-read-only'),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: AppColors.bg2, borderRadius: BorderRadius.circular(12)),
    child: Row(
      children: [
        Icon(LucideIcons.lock, size: 17, color: AppColors.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: TextStyle(color: AppColors.ink2, fontSize: 13)),
        ),
      ],
    ),
  );
}
