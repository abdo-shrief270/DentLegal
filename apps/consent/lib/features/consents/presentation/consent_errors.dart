import 'package:dl_core/api/api_error.dart';

import '../../../core/l10n/access_errors.dart';
import '../../../l10n/app_localizations.dart';

/// The failures of the consent routes (docs/dental-consent-api.md §8) the screens tell apart.
enum ConsentErrorKind {
  /// 422 `template_not_published`: a procedure has no approved template (`details.procedure_id`).
  templateNotPublished,

  /// 403 `entitlement_required`.
  entitlement,

  /// 403 `grant_required`: an employee without `consents.prepare` / `consents.view` from this doctor.
  grant,

  /// 403 `clinic_membership_required` or another 403.
  forbidden,

  /// 422 `validation_failed`.
  validation,

  /// 422 `ocr_job_invalid`.
  ocrJob,

  /// 409 `consent_not_draft`.
  notDraft,

  /// 404 `not_found`.
  notFound,

  /// No connection or a timeout.
  offline,
  unexpected,
}

ConsentErrorKind consentErrorKind(Object error) {
  if (isOfflineError(error)) return ConsentErrorKind.offline;
  if (error is! ApiError) return ConsentErrorKind.unexpected;
  return switch (error.code) {
    'template_not_published' => ConsentErrorKind.templateNotPublished,
    'entitlement_required' => ConsentErrorKind.entitlement,
    'grant_required' => ConsentErrorKind.grant,
    'validation_failed' => ConsentErrorKind.validation,
    'ocr_job_invalid' => ConsentErrorKind.ocrJob,
    'consent_not_draft' => ConsentErrorKind.notDraft,
    'not_found' => ConsentErrorKind.notFound,
    _ when error.status == 403 => ConsentErrorKind.forbidden,
    _ when error.status == 404 => ConsentErrorKind.notFound,
    _ => ConsentErrorKind.unexpected,
  };
}

/// The procedure a `template_not_published` refers to, if the server named it.
String? unpublishedProcedureId(Object error) => error is ApiError && error.code == 'template_not_published' ? error.details['procedure_id'] as String? : null;

/// The field codes of a 422 (`error.details.codes`, `{field: [code]}`).
Map<String, List<String>> validationCodes(Object error) {
  final codes = error is ApiError ? error.details['codes'] : null;
  if (codes is! Map) return const {};
  return {
    for (final e in codes.entries)
      if (e.value is List) '${e.key}': [for (final c in e.value as List) '$c'],
  };
}

/// The position of the procedure a `procedure_not_selectable` refers to (`procedures.<i>.procedure_id`).
int? notSelectableProcedureIndex(Object error) {
  for (final MapEntry(:key, :value) in validationCodes(error).entries) {
    final m = RegExp(r'^procedures\.(\d+)\.procedure_id$').firstMatch(key);
    if (m != null && value.contains('procedure_not_selectable')) return int.parse(m[1]!);
  }
  return null;
}

String _validationMessage(AppLocalizations l10n, Object error, String? procedureName) {
  final codes = validationCodes(error);
  if (codes['patient_id']?.contains('not_found') ?? false) return l10n.consentErrorPatientNotFound;
  if (notSelectableProcedureIndex(error) != null) {
    return procedureName == null ? l10n.consentErrorProcedureNotSelectable : l10n.consentErrorProcedureNotSelectableFor(procedureName);
  }
  if (codes['general_template_id']?.contains('template_not_selectable') ?? false) return l10n.consentErrorGeneralNotSelectable;
  return l10n.consentErrorValidation;
}

String _unpublishedMessage(AppLocalizations l10n, Object error, String? procedureName) {
  final details = error is ApiError ? error.details : const <String, dynamic>{};
  if (details['template_kind'] == 'ga') return l10n.consentErrorGaTemplateMissing;
  if (details['template_code'] != null) return l10n.consentErrorModuleNotPublished;
  if (details['template_id'] != null && details['procedure_id'] == null) return l10n.consentErrorGeneralNotPublished;
  return procedureName == null ? l10n.consentErrorTemplateNotPublished : l10n.consentErrorTemplateNotPublishedFor(procedureName);
}

/// What to tell the user, in the app's language. [procedureName] names the procedure of a `template_not_published`
/// or a `procedure_not_selectable`.
String consentErrorMessage(AppLocalizations l10n, Object error, {String? procedureName}) => switch (consentErrorKind(error)) {
  ConsentErrorKind.templateNotPublished => _unpublishedMessage(l10n, error, procedureName),
  ConsentErrorKind.entitlement => l10n.consentErrorEntitlement,
  ConsentErrorKind.grant => l10n.consentErrorGrant,
  ConsentErrorKind.forbidden => accessErrorMessage(l10n, error) ?? l10n.patientAccessForbidden,
  ConsentErrorKind.validation => _validationMessage(l10n, error, procedureName),
  ConsentErrorKind.ocrJob => l10n.consentErrorOcrJob,
  ConsentErrorKind.notDraft => l10n.consentErrorNotDraft,
  ConsentErrorKind.notFound => l10n.consentErrorNotFound,
  ConsentErrorKind.offline => l10n.consentErrorOffline,
  ConsentErrorKind.unexpected => l10n.errorUnexpected,
};
