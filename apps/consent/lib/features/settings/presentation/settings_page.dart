import 'package:dl_core/api/api_config.dart';
import 'package:dl_core/legal/legal_info.dart';
import 'package:dl_core/security/app_lock.dart';
import 'package:dl_core/settings/theme_setting.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/section_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/settings/locale_setting.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../clinics/presentation/clinic_details_page.dart' show ClinicLinkTile;
import '../../clinics/presentation/clinic_picker.dart';
import '../../clinics/presentation/clinic_providers.dart';
import '../../clinics/presentation/clinic_routes.dart';
import '../../clinics/presentation/clinic_ui.dart';

/// Language, appearance, the biometric lock and sign-out. All kept on the device.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = ref.watch(localeSettingProvider);
    final theme = ref.watch(themeSettingProvider);
    final lock = ref.watch(appLockProvider);
    final session = ref.watch(authControllerProvider);
    final scope = ref.watch(clinicScopeProvider);
    final clinics = ref.watch(clinicContextProvider).value?.clinics ?? const [];
    final canSwitch = clinics.length > 1 || (scope?.isStaff == true && scope!.access.doctors.length > 1);
    final lang = Localizations.localeOf(context).languageCode;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.sectionSettings)),
      body: SafeArea(
        child: ListView(
          key: const Key('settings-list'),
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          children: [
            SectionTitle(l10n.settingsLanguage, icon: LucideIcons.languages),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                key: const Key('settings-language'),
                showSelectedIcon: false,
                segments: [
                  for (final l in LocaleSetting.supported)
                    ButtonSegment(
                      value: l.languageCode,
                      label: Text(lookupAppLocalizations(l).languageName, key: Key('language-${l.languageCode}')),
                    ),
                ],
                selected: {locale.languageCode},
                onSelectionChanged: (s) => ref.read(localeSettingProvider.notifier).set(LocaleSetting.supported.firstWhere((l) => l.languageCode == s.single)),
              ),
            ),
            SectionTitle(l10n.settingsAppearance, icon: LucideIcons.sunMoon),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ThemeMode>(
                key: const Key('settings-theme'),
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: ThemeMode.system, label: Text(l10n.themeSystem)),
                  ButtonSegment(value: ThemeMode.light, label: Text(l10n.themeLight)),
                  ButtonSegment(value: ThemeMode.dark, label: Text(l10n.themeDark)),
                ],
                selected: {theme},
                onSelectionChanged: (s) => ref.read(themeSettingProvider.notifier).set(s.single),
              ),
            ),
            SectionTitle(l10n.settingsSecurity, icon: LucideIcons.shieldCheck),
            AppCard(
              padding: EdgeInsets.zero,
              child: SwitchListTile(
                key: const Key('settings-biometric'),
                value: lock.available && lock.enabled,
                onChanged: lock.available ? (v) => ref.read(appLockProvider.notifier).setEnabled(v) : null,
                secondary: const Icon(LucideIcons.lockKeyhole),
                title: Text(l10n.settingsBiometricLock),
                subtitle: Text(lock.available ? l10n.settingsBiometricLockHint : l10n.settingsBiometricUnavailable),
              ),
            ),
            if (scope != null) ...[
              // The selected clinic: owners and admins manage it, other members see it read-only.
              SectionTitle(l10n.clinicSettingsSection, icon: LucideIcons.building2),
              ClinicLinkTile(
                key: const Key('settings-clinic-details'),
                icon: LucideIcons.building2,
                title: scope.clinic.name(lang),
                subtitle: scope.role.canManage ? l10n.clinicSettingsManage(scope.role.label(l10n)) : l10n.clinicSettingsView(scope.role.label(l10n)),
                onTap: () => context.push(ClinicLocations.details(scope.clinic.id)),
              ),
              const SizedBox(height: 10),
              ClinicLinkTile(
                key: const Key('settings-clinic-branding'),
                icon: LucideIcons.image,
                title: l10n.brandingTitle,
                subtitle: l10n.brandingHint,
                onTap: () => context.push(ClinicLocations.branding(scope.clinic.id)),
              ),
              if (scope.role.isDoctor) ...[
                const SizedBox(height: 10),
                ClinicLinkTile(
                  key: const Key('settings-clinic-members'),
                  icon: LucideIcons.users,
                  title: l10n.clinicMembersTitle,
                  subtitle: l10n.clinicMembersHint,
                  onTap: () => context.push(ClinicLocations.members(scope.clinic.id)),
                ),
                const SizedBox(height: 10),
                ClinicLinkTile(
                  key: const Key('settings-clinic-grants'),
                  icon: LucideIcons.keyRound,
                  title: l10n.staffGrantsTitle,
                  subtitle: l10n.staffGrantsHint,
                  onTap: () => context.push(ClinicLocations.grants(scope.clinic.id)),
                ),
              ],
              if (canSwitch || !scope.isStaff) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const Key('settings-clinic-switch'),
                  onPressed: () => showClinicSwitcher(context, ref),
                  icon: const Icon(LucideIcons.arrowLeftRight, size: 18),
                  label: Text(canSwitch ? l10n.clinicSwitch : l10n.clinicCreateAnother),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                ),
              ],
            ],
            // Saudi rules: the approving lawyer and the commercial registration are shown in the app.
            SectionTitle(l10n.settingsLegal, icon: LucideIcons.scale),
            ClinicLinkTile(
              key: const Key('settings-lawyer'),
              icon: LucideIcons.gavel,
              title: l10n.settingsLawyer,
              subtitle: l10n.settingsLawyerDetails(LegalInfo.lawyerName, ltr(LegalInfo.lawyerLicence)),
              onTap: null,
            ),
            const SizedBox(height: 10),
            ClinicLinkTile(
              key: const Key('settings-privacy'),
              icon: LucideIcons.shieldCheck,
              title: l10n.settingsPrivacy,
              subtitle: l10n.settingsOpensInBrowser,
              onTap: () => _open(context, LegalInfo.consentPrivacyUrl),
            ),
            const SizedBox(height: 10),
            ClinicLinkTile(
              key: const Key('settings-terms'),
              icon: LucideIcons.fileText,
              title: l10n.settingsTerms,
              subtitle: l10n.settingsOpensInBrowser,
              onTap: () => _open(context, LegalInfo.termsUrl),
            ),
            SectionTitle(l10n.settingsAccount, icon: LucideIcons.userRound),
            if (session != null) ...[
              Text(l10n.settingsSignedInAs(session.displayName), style: TextStyle(color: AppColors.muted, fontSize: 13.5)),
              const SizedBox(height: 12),
            ],
            OutlinedButton.icon(
              key: const Key('settings-sign-out'),
              onPressed: () => ref.read(authControllerProvider.notifier).logout(),
              icon: Icon(LucideIcons.logOut, size: 18, color: AppColors.red600),
              label: Text(l10n.signOut, style: TextStyle(color: AppColors.red600)),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
            const SizedBox(height: 24),
            Text(
              l10n.settingsLegalFooter(ltr(ApiConfig.appVersion), LegalInfo.crHolder, ltr(LegalInfo.crNumber)),
              key: const Key('settings-legal-footer'),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _open(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  final failed = AppLocalizations.of(context).settingsLinkFailed;
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok) messenger.showSnackBar(SnackBar(content: Text(failed)));
}
