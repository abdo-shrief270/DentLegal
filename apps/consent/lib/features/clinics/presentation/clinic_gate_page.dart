import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/language_button.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/clinic_models.dart';
import 'clinic_form.dart';
import 'clinic_picker.dart';
import 'clinic_providers.dart';
import 'clinic_ui.dart';

/// After the entitlement check, before the app: loads `GET /dc/me/context`, then a doctor without a clinic creates
/// their first one, and someone with several clinics (or an employee with several doctors) chooses.
class ClinicGatePage extends ConsumerWidget {
  const ClinicGatePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final gate = ref.watch(clinicGateProvider);
    final session = ref.watch(authControllerProvider);
    final value = ref.watch(clinicContextProvider).value;

    final title = switch (gate) {
      ClinicGate.none when session?.isStaff != true => l10n.clinicCreateFirstTitle,
      ClinicGate.choose => l10n.clinicPickerTitle,
      _ => l10n.appName,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          const LanguageButton(),
          IconButton(
            key: const Key('clinic-gate-sign-out'),
            tooltip: l10n.signOut,
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
            icon: const Icon(LucideIcons.logOut),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: switch (gate) {
          ClinicGate.checking || ClinicGate.ready => _Message(icon: null, text: l10n.clinicLoading),
          ClinicGate.failed => _Message(
            icon: LucideIcons.cloudOff,
            text: l10n.clinicLoadFailed,
            action: FilledButton.icon(
              key: const Key('clinic-gate-retry'),
              onPressed: () => ref.invalidate(clinicContextProvider),
              icon: const Icon(LucideIcons.refreshCw, size: 18),
              label: Text(l10n.retry),
            ),
          ),
          ClinicGate.none when session?.isStaff == true => _Message(icon: LucideIcons.building2, text: l10n.clinicNoneStaff),
          ClinicGate.none => const _FirstClinic(),
          ClinicGate.choose => ClinicPicker(context: value!),
        },
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData? icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon == null)
            const CircularProgressIndicator()
          else
            CircleAvatar(
              radius: 32,
              backgroundColor: BrandColors.soft,
              child: Icon(icon, size: 28, color: BrandColors.primary),
            ),
          const SizedBox(height: 16),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
          if (action != null) ...[const SizedBox(height: 20), action!],
        ],
      ),
    ),
  );
}

/// «Create your first clinic», pre-filled with the facility name and city from the doctor's DentLegal profile.
class _FirstClinic extends ConsumerStatefulWidget {
  const _FirstClinic();

  @override
  ConsumerState<_FirstClinic> createState() => _FirstClinicState();
}

class _FirstClinicState extends ConsumerState<_FirstClinic> {
  bool _busy = false;

  Future<void> _create(ClinicDraft draft) async {
    setState(() => _busy = true);
    try {
      await createClinicAndSelect(ref, draft);
    } on Object catch (e) {
      if (mounted) showClinicError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(authControllerProvider)?.profile;
    final fromProfile = profile != null && profile.facility.trim().isNotEmpty;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        Text(l10n.clinicCreateFirstBody, style: TextStyle(color: AppColors.muted)),
        if (fromProfile) ...[
          const SizedBox(height: 12),
          AppCard(
            color: BrandColors.soft,
            borderColor: BrandColors.soft,
            child: Row(
              children: [
                Icon(LucideIcons.info, size: 18, color: BrandColors.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(l10n.clinicCreateFromProfile, style: const TextStyle(fontSize: 13))),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        ClinicForm(
          initial: ClinicDraft(nameAr: profile?.facility ?? '', city: profile?.city),
          submitLabel: l10n.clinicCreateButton,
          busy: _busy,
          onSubmit: _create,
        ),
      ],
    );
  }
}

/// `POST /dc/clinics`, then the new clinic becomes the selected one and the context reloads.
Future<Clinic> createClinicAndSelect(WidgetRef ref, ClinicDraft draft) async {
  final clinic = await ref.read(clinicRepositoryProvider).createClinic(draft);
  await ref.read(clinicSelectionProvider.notifier).select(clinic.id);
  ref.invalidate(clinicContextProvider);
  return clinic;
}

/// Another clinic, from the switcher.
class CreateClinicPage extends ConsumerStatefulWidget {
  const CreateClinicPage({super.key});

  @override
  ConsumerState<CreateClinicPage> createState() => _CreateClinicPageState();
}

class _CreateClinicPageState extends ConsumerState<CreateClinicPage> {
  bool _busy = false;

  Future<void> _create(ClinicDraft draft) async {
    setState(() => _busy = true);
    try {
      await createClinicAndSelect(ref, draft);
      if (mounted) context.pop();
    } on Object catch (e) {
      if (mounted) showClinicError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.clinicCreateAnother)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            ClinicForm(
              initial: const ClinicDraft(nameAr: ''),
              submitLabel: l10n.clinicCreateButton,
              busy: _busy,
              onSubmit: _create,
            ),
          ],
        ),
      ),
    );
  }
}
