import 'package:dl_core/utils/dates.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../l10n/app_localizations.dart';
import '../../domain/consent_models.dart';

String consentStatusLabel(AppLocalizations l10n, ConsentStatus status) => switch (status) {
  ConsentStatus.draft => l10n.consentStatusDraft,
  ConsentStatus.awaitingPatientReview => l10n.consentStatusAwaitingPatientReview,
  ConsentStatus.awaitingFingerprint => l10n.consentStatusAwaitingFingerprint,
  ConsentStatus.awaitingSignature => l10n.consentStatusAwaitingSignature,
  ConsentStatus.awaitingDoctorFinalization => l10n.consentStatusAwaitingDoctorFinalization,
  ConsentStatus.signed => l10n.consentStatusSigned,
  ConsentStatus.declined => l10n.consentStatusDeclined,
  ConsentStatus.withdrawn => l10n.consentStatusWithdrawn,
  ConsentStatus.superseded => l10n.consentStatusSuperseded,
  ConsentStatus.other => l10n.consentStatusOther,
};

String consentKindLabel(AppLocalizations l10n, ConsentKind kind) => switch (kind) {
  ConsentKind.treatment => l10n.consentKindTreatment,
  ConsentKind.general => l10n.consentKindGeneral,
  ConsentKind.ga => l10n.consentKindGa,
};

String layoutLabel(AppLocalizations l10n, LanguageLayout layout) =>
    layout == LanguageLayout.sideBySide ? l10n.wizardLayoutSideBySide : l10n.wizardLayoutSequential;

/// A record's status as a coloured pill.
class ConsentStatusBadge extends StatelessWidget {
  const ConsentStatusBadge({super.key, required this.status});

  final ConsentStatus status;

  @override
  Widget build(BuildContext context) {
    final (tone, icon) = switch (status) {
      ConsentStatus.draft => (Tone.amber, LucideIcons.filePen),
      ConsentStatus.awaitingPatientReview || ConsentStatus.awaitingFingerprint || ConsentStatus.awaitingSignature => (Tone.blue, LucideIcons.hourglass),
      ConsentStatus.awaitingDoctorFinalization => (Tone.violet, LucideIcons.stamp),
      ConsentStatus.signed => (Tone.green, LucideIcons.badgeCheck),
      ConsentStatus.declined || ConsentStatus.withdrawn => (Tone.red, LucideIcons.ban),
      ConsentStatus.superseded || ConsentStatus.other => (Tone.gray, LucideIcons.archive),
    };
    return ToneBadge(consentStatusLabel(AppLocalizations.of(context), status), key: Key('consent-status-${status.code}'), tone: tone, icon: icon);
  }
}

/// A date in the app's language with Western digits, e.g. «19 ديسمبر 2026» / "Dec 19, 2026".
String formatConsentDate(BuildContext context, DateTime? date) {
  if (date == null) return '';
  final local = date.toLocal();
  return Localizations.localeOf(context).languageCode == 'ar' ? AppDates.gregorian(local) : DateFormat.yMMMd('en').format(local);
}
