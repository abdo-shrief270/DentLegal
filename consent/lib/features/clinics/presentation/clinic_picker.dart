import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/clinic_models.dart';
import 'clinic_providers.dart';
import 'clinic_routes.dart';
import 'clinic_ui.dart';

/// Choose the clinic, then (employees) the doctor to act for. Used after sign-in when there is more than one choice,
/// and in the switcher sheet. [onChosen] runs after the choice is saved.
class ClinicPicker extends ConsumerStatefulWidget {
  const ClinicPicker({super.key, required this.context, this.onChosen, this.shrinkWrap = false});

  final ClinicContext context;
  final VoidCallback? onChosen;
  final bool shrinkWrap;

  @override
  ConsumerState<ClinicPicker> createState() => _ClinicPickerState();
}

class _ClinicPickerState extends ConsumerState<ClinicPicker> {
  /// An employee's clinic whose doctors are listed; straight away when they work in one clinic only.
  late ClinicAccess? _doctorsOf = widget.context.isStaff && widget.context.clinics.length == 1 ? widget.context.clinics.single : null;

  Future<void> _chooseClinic(ClinicAccess access) async {
    if (widget.context.isStaff && access.doctors.length != 1) {
      setState(() => _doctorsOf = access);
      return;
    }
    await _save(access, access.doctors.firstOrNull);
  }

  Future<void> _save(ClinicAccess access, ContextDoctor? doctor) async {
    await ref.read(clinicSelectionProvider.notifier).select(access.clinic.id, doctorId: widget.context.isStaff ? doctor?.id : null);
    widget.onChosen?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final current = ref.watch(clinicScopeProvider);
    final lang = Localizations.localeOf(context).languageCode;
    final doctorsOf = _doctorsOf;

    final children = <Widget>[
      if (doctorsOf == null) ...[
        Text(widget.context.isStaff ? l10n.clinicPickerStaffHint : l10n.clinicPickerHint, style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 12),
        for (final access in widget.context.clinics) ...[
          _OptionCard(
            key: Key('clinic-option-${access.clinic.id}'),
            selected: current?.clinic.id == access.clinic.id,
            leading: _ClinicMark(clinic: access.clinic),
            title: access.clinic.name(lang),
            subtitle: [
              access.clinic.city,
              if (lang == 'ar' && access.clinic.nameEn != null) access.clinic.nameEn,
              if (!widget.context.isStaff && access.doctors.isEmpty) l10n.clinicManageOnly,
            ].whereType<String>().join(' · '),
            trailing: MemberBadges(role: access.clinic.myRole),
            onTap: () => _chooseClinic(access),
          ),
          const SizedBox(height: 10),
        ],
        // Another clinic, from the switcher (the first one is created on its own screen).
        if (!widget.context.isStaff && current != null)
          TextButton.icon(
            key: const Key('clinic-picker-add'),
            onPressed: () {
              final router = GoRouter.of(context);
              widget.onChosen?.call();
              router.push(ClinicLocations.create);
            },
            icon: const Icon(LucideIcons.plus, size: 18),
            label: Text(l10n.clinicCreateAnother),
          ),
      ] else ...[
        Row(
          children: [
            if (widget.context.clinics.length > 1)
              IconButton(
                key: const Key('clinic-picker-back'),
                tooltip: l10n.clinicPickerBack,
                onPressed: () => setState(() => _doctorsOf = null),
                icon: Icon(Directionality.of(context) == TextDirection.rtl ? LucideIcons.arrowRight : LucideIcons.arrowLeft),
              ),
            Expanded(child: Text(doctorsOf.clinic.name(lang), style: Theme.of(context).textTheme.titleMedium)),
          ],
        ),
        const SizedBox(height: 4),
        Text(l10n.clinicPickerDoctorHint, style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 12),
        if (doctorsOf.doctors.isEmpty)
          AppCard(
            child: Row(
              children: [
                Icon(LucideIcons.lock, color: AppColors.amber600),
                const SizedBox(width: 10),
                Expanded(child: Text(l10n.clinicPickerNoDoctors)),
              ],
            ),
          ),
        for (final doctor in doctorsOf.doctors) ...[
          _OptionCard(
            key: Key('doctor-option-${doctor.id}'),
            selected: current?.clinic.id == doctorsOf.clinic.id && current?.doctor?.id == doctor.id,
            leading: CircleAvatar(
              backgroundColor: BrandColors.soft,
              child: Icon(LucideIcons.stethoscope, color: BrandColors.primary, size: 20),
            ),
            title: doctor.name,
            subtitle: l10n.clinicPickerPermissionCount(doctor.permissions.length),
            onTap: () => _save(doctorsOf, doctor),
          ),
          const SizedBox(height: 10),
        ],
      ],
    ];
    return ListView(shrinkWrap: widget.shrinkWrap, padding: const EdgeInsets.fromLTRB(18, 8, 18, 24), children: children);
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    super.key,
    required this.selected,
    required this.leading,
    required this.title,
    required this.subtitle,
    this.trailing,
    required this.onTap,
  });

  final bool selected;
  final Widget leading;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: AppCard(
      borderColor: selected ? BrandColors.primary : null,
      onTap: onTap,
      child: Row(
        children: [
          SizedBox(width: 46, height: 46, child: leading),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                if (subtitle.isNotEmpty) Text(subtitle, style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
                if (trailing case final t?) ...[const SizedBox(height: 6), t],
              ],
            ),
          ),
          if (selected) Icon(LucideIcons.circleCheck, color: BrandColors.primary),
        ],
      ),
    ),
  );
}

/// The clinic's active logo in a rounded box, or a building icon.
class _ClinicMark extends StatelessWidget {
  const _ClinicMark({required this.clinic});

  final Clinic clinic;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(
      color: clinic.activeLogo == null ? BrandColors.soft : Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.line),
    ),
    child: clinic.activeLogo == null ? Icon(LucideIcons.building2, color: BrandColors.primary) : ClinicLogoImage(logo: clinic.activeLogo!),
  );
}

/// The current clinic (and doctor, for an employee) as a compact button; opens the picker in a sheet.
class ClinicSwitcher extends ConsumerWidget {
  const ClinicSwitcher({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(clinicScopeProvider);
    if (scope == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final subtitle = switch (scope.doctor) {
      final doctor? when scope.isStaff => l10n.clinicActingFor(doctor.name),
      null => '${scope.role.label(l10n)} · ${l10n.clinicManageOnly}',
      _ => scope.role.label(l10n),
    };
    return Semantics(
      button: true,
      label: l10n.clinicSwitch,
      child: AppCard(
        key: const Key('clinic-switcher'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        onTap: () => showClinicSwitcher(context, ref),
        child: Row(
          children: [
            SizedBox(width: 38, height: 38, child: _ClinicMark(clinic: scope.clinic)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    scope.clinic.name(lang),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            Icon(LucideIcons.chevronsUpDown, size: 18, color: AppColors.faint),
          ],
        ),
      ),
    );
  }
}

Future<void> showClinicSwitcher(BuildContext context, WidgetRef ref) async {
  final value = ref.read(clinicContextProvider).value;
  if (value == null) return;
  final l10n = AppLocalizations.of(context);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(l10n.clinicSwitch, style: Theme.of(sheet).textTheme.titleLarge),
            ),
            Flexible(
              child: ClinicPicker(context: value, shrinkWrap: true, onChosen: () => Navigator.of(sheet).pop()),
            ),
          ],
        ),
      ),
    ),
  );
}
