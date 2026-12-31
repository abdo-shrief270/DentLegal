import 'package:dl_core/api/api_error.dart';

import '../../../l10n/app_localizations.dart';
import '../../consents/presentation/consent_errors.dart';

/// What to tell the user about a failure of the signing routes (contract §11), in the app's language. Anything that
/// is not a signing error falls back to the record errors.
String signingErrorMessage(AppLocalizations l10n, Object error) {
  if (error is ApiError) {
    switch (error.code) {
      case 'preview_required':
        return l10n.signErrorPreviewRequired;
      case 'revision_conflict':
        return l10n.signErrorRevisionConflict;
      case 'document_changed':
        return l10n.signErrorDocumentChanged;
      case 'invalid_transition':
        return l10n.signErrorInvalidTransition;
      case 'invalid_state':
        return l10n.signErrorInvalidState;
      case 'signature_required':
        return l10n.signErrorSignatureMissing;
      case 'signature_invalid':
        return signatureInvalidMessage(l10n, error.details['reason'] as String?);
      case 'grant_required':
        return l10n.signErrorGrant;
      case 'doctor_required':
        return l10n.signErrorDoctorOnly;
      case 'witness_limit':
        return l10n.witnessErrorLimit;
      case 'witnesses_changed':
        return l10n.witnessErrorChanged;
      case 'validation_failed':
        return _validation(l10n, error);
    }
  }
  return consentErrorMessage(l10n, error);
}

/// `signature_invalid` by `details.reason`.
String signatureInvalidMessage(AppLocalizations l10n, String? reason) => switch (reason) {
  'blank' => l10n.signErrorSignatureBlank,
  'too_small' => l10n.signErrorSignatureTooSmall,
  'reused' => l10n.signErrorSignatureReused,
  _ => l10n.signErrorSignatureBadImage,
};

String _validation(AppLocalizations l10n, ApiError error) {
  final codes = validationCodes(error);
  if (codes['signatory.role']?.contains('guardian_required') ?? false) return l10n.signErrorGuardianRequired;
  if (codes.keys.any((k) => k.startsWith('signatory.'))) return l10n.signErrorSignatory;
  if (codes['agreed']?.contains('accepted') ?? false) return l10n.signErrorAgreed;
  if (codes['image']?.contains('required') ?? false) return l10n.signErrorSignatureMissing;
  if (codes['full_name']?.contains('required') ?? false) return l10n.witnessNameRequired;
  if (codes.containsKey('full_name')) return l10n.witnessNameInvalid;
  return l10n.consentErrorValidation;
}
