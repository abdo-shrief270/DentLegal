import 'package:dl_core/api/api_error.dart';

import '../../../l10n/app_localizations.dart';
import '../../consents/presentation/consent_errors.dart';
import '../domain/change_rules.dart';

/// The current revision a 409 `revision_conflict` names (`details.current_revision_no`), or null for another error.
int? conflictRevision(Object error) {
  if (error is! ApiError || error.code != 'revision_conflict') return null;
  return (error.details['current_revision_no'] as num?)?.toInt() ?? 0;
}

/// The message for one refused change (`details.changes[].code`, or a text field code). Unknown codes read as a
/// generic refusal.
String changeErrorMessage(AppLocalizations l10n, String code) => switch (code) {
  ChangeRules.blockNotFound || 'not_found' => l10n.customErrorBlockMissing,
  ChangeRules.blockLocked => l10n.customErrorLocked,
  ChangeRules.advancedModeRequired => l10n.customErrorAdvancedMode,
  ChangeRules.additionOnly => l10n.customErrorAdditionOnly,
  ChangeRules.blockMandatory => l10n.customErrorMandatory,
  ChangeRules.reasonRequired => l10n.customErrorReasonRequired,
  ChangeRules.textTooLong || ChangeRules.max => l10n.customErrorTooLong(ChangeRules.maxLength),
  ChangeRules.noChange => l10n.customErrorNoChange,
  ChangeRules.required => l10n.customErrorTextMissing,
  ChangeRules.htmlNotAllowed => l10n.customErrorHtml,
  ChangeRules.unclosedBold => l10n.customErrorUnclosedBold,
  ChangeRules.placeholderNotAllowed => l10n.customErrorPlaceholder,
  _ => l10n.customErrorChangeRefused,
};

/// What to tell the user about a failed customisation call, in Arabic or English.
String customErrorMessage(AppLocalizations l10n, Object error) {
  if (error is ApiError) {
    if (error.code == 'revision_conflict') return l10n.customErrorConflict;
    if (error.code == 'consent_not_draft') return l10n.customErrorNotDraft;
    // Refused changes: each is shown on its block.
    if (error.details['changes'] is List) return l10n.customErrorSomeRefused;
    final codes = error.details['codes'];
    if (codes is Map && codes.keys.any((k) => '$k'.startsWith('changes.'))) return l10n.customErrorSomeRefused;
    if (codes is Map && codes['changes'] is List && (codes['changes'] as List).contains('max')) return l10n.customErrorTooManyChanges(ChangeRules.maxChanges);
  }
  return consentErrorMessage(l10n, error);
}

/// What to tell the user about a refused proposal (`block_keys` codes of a 422 `validation_failed`).
String proposalErrorMessage(AppLocalizations l10n, Object error) {
  final codes = error is ApiError && error.details['codes'] is Map ? (error.details['codes'] as Map) : const {};
  final all = [
    for (final v in codes.values)
      if (v is List) ...v.map((c) => '$c'),
  ];
  if (all.contains('mixed_templates')) return l10n.customReviewMixed;
  if (all.contains('not_proposable')) return l10n.customReviewNotProposable;
  if (all.contains('unchanged')) return l10n.customReviewUnchanged;
  return customErrorMessage(l10n, error);
}
