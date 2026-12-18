import 'package:dl_core/security/app_lock.dart';
import 'package:dl_core/settings/theme_setting.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/section_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/settings/locale_setting.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/auth_controller.dart';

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

    return Scaffold(
      appBar: AppBar(title: Text(l10n.sectionSettings)),
      body: SafeArea(
        child: ListView(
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
                secondary: const Icon(LucideIcons.fingerprint),
                title: Text(l10n.settingsBiometricLock),
                subtitle: Text(lock.available ? l10n.settingsBiometricLockHint : l10n.settingsBiometricUnavailable),
              ),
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
          ],
        ),
      ),
    );
  }
}
