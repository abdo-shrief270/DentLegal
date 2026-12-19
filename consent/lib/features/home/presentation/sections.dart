import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';

/// The dashboard's sections.
enum HomeSection {
  newConsent('new-consent', LucideIcons.filePlus2),
  records('records', LucideIcons.archive),
  patients('patients', LucideIcons.users),
  templates('templates', LucideIcons.layoutTemplate),
  settings('settings', LucideIcons.settings);

  const HomeSection(this.path, this.icon);

  /// Under `/home` (settings is `/settings`).
  final String path;
  final IconData icon;

  /// Has its own screens; the others open the «coming soon» page.
  bool get built => true;

  String get location => this == settings ? '/settings' : '/home/$path';

  String title(AppLocalizations l10n) => switch (this) {
    newConsent => l10n.sectionNewConsent,
    records => l10n.sectionRecords,
    patients => l10n.sectionPatients,
    templates => l10n.sectionTemplates,
    settings => l10n.sectionSettings,
  };

  String hint(AppLocalizations l10n) => switch (this) {
    newConsent => l10n.sectionNewConsentHint,
    records => l10n.sectionRecordsHint,
    patients => l10n.sectionPatientsHint,
    templates => l10n.sectionTemplatesHint,
    settings => l10n.sectionSettingsHint,
  };
}
