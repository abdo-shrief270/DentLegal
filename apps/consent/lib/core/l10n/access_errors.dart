import 'package:dl_core/api/api_error.dart';

import '../../l10n/app_localizations.dart';

/// The `/dc` refusals that mean "not allowed here" rather than "something failed", in the app's language:
/// no active membership in the selected clinic (`clinic_membership_required`, from `dc.scope`), no grant from the
/// doctor (`grant_required`), no subscription (`entitlement_required`), or another 403. Null for any other error.
String? accessErrorMessage(AppLocalizations l10n, Object error) {
  if (error is! ApiError) return null;
  return switch (error.code) {
    'clinic_membership_required' => l10n.patientAccessClinic,
    'grant_required' => l10n.patientAccessGrant,
    'entitlement_required' => l10n.patientAccessEntitlement,
    _ when error.status == 403 => l10n.patientAccessForbidden,
    _ => null,
  };
}

/// No connection, or the server took too long.
bool isOfflineError(Object error) => error is ApiError && (error.code == ApiError.network.code || error.code == ApiError.timeout.code);

/// What to tell the user about a failed request.
String errorMessage(AppLocalizations l10n, Object error) =>
    accessErrorMessage(l10n, error) ?? (isOfflineError(error) ? l10n.patientErrorOffline : l10n.errorUnexpected);
