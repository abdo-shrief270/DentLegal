import 'package:dl_core/api/api_error.dart';

import '../../../l10n/app_localizations.dart';
import '../../consents/presentation/consent_errors.dart';
import '../../signing/presentation/signing_errors.dart';

/// Finalisation failed before anything was signed (docgen down or a render error): the record is unchanged, the
/// signature kept, and trying again is safe.
bool isPdfFailure(Object error) => error is ApiError && (error.code == 'pdf_failed' || error.code == 'finalize_failed');

/// What to tell the user about a failure of the §12 routes, in the app's language. Anything else falls back to the
/// signing and record errors.
String lifecycleErrorMessage(AppLocalizations l10n, Object error) {
  if (error is ApiError) {
    switch (error.code) {
      case 'pdf_failed' || 'finalize_failed':
        return l10n.finalErrorPdf;
      case 'ga_not_signed':
        return l10n.finalErrorGaNotSigned;
      case 'revision_conflict':
        return l10n.finalErrorRevisionConflict;
      case 'document_changed':
        return l10n.finalErrorDocumentChanged;
      case 'doctor_required':
        return l10n.finalErrorDoctorOnly;
      case 'confirmation_required':
        return l10n.finalErrorConfirmationRequired;
      case 'parent_kind_not_allowed':
        return l10n.finalErrorParentKind;
      case 'consent_not_signed':
        return l10n.finalErrorNotSigned;
      case 'withdrawal_exists':
        return l10n.finalErrorWithdrawalExists;
      case 'correction_exists':
        return l10n.finalErrorCorrectionExists;
      case 'file_link_failed':
        return l10n.finalErrorDownload;
      case 'template_not_published' when error.details['template_kind'] == 'withdrawal' || error.details['template_kind'] == 'addendum':
        return l10n.finalErrorTemplateMissing;
      case 'validation_failed':
        final codes = validationCodes(error);
        if (codes.keys.any((k) => const {'reason', 'text_ar', 'text_en'}.contains(k))) return l10n.finalErrorForm;
    }
  }
  return signingErrorMessage(l10n, error);
}

/// The record named in a `withdrawal_exists` / `correction_exists` / `ga_not_signed`, to open it.
String? lifecycleErrorRecordId(Object error) {
  if (error is! ApiError) return null;
  return switch (error.code) {
    'withdrawal_exists' || 'correction_exists' => error.details['consent_id'] as String?,
    'ga_not_signed' => error.details['ga_consent_id'] as String?,
    _ => null,
  };
}
