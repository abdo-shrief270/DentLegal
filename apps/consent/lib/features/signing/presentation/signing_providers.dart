import 'package:dl_core/api/api_config.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../clinics/presentation/clinic_providers.dart';
import '../../consents/data/fake_consent_repository.dart';
import '../../consents/presentation/consent_providers.dart';
import '../data/fake_signing_repository.dart';
import '../data/http_signing_repository.dart';
import '../domain/signing_models.dart';
import 'staff_verifier.dart';

part 'signing_providers.g.dart';

/// The §11 routes: the HTTP API, or in fake mode the session over the fake records (which must then be the fake).
@Riverpod(keepAlive: true)
SigningRepository signingRepository(Ref ref) {
  if (ApiConfig.useRealApi) return HttpSigningRepository(ref.watch(dcApiClientProvider));
  return FakeSigningRepository(
    consents: ref.watch(consentRepositoryProvider) as FakeConsentRepository,
    // The server renders the PDF during finalisation: a few seconds.
    finalizeLatencyMs: 2500,
    isDoctor: () => !(ref.read(authControllerProvider)?.isStaff ?? false),
  );
}

/// What leaving patient mode asks of the clinic user: the app lock (biometric), or their password.
@Riverpod(keepAlive: true)
StaffVerifier staffVerifier(Ref ref) => AppLockStaffVerifier(ref);

Duration? _noRetry(int retryCount, Object error) => null;

/// The signing evidence for the doctor's review. Not kept once the screen is gone.
@Riverpod(retry: _noRetry)
Future<SigningEvidence> signingEvidence(Ref ref, String consentId) => ref.watch(signingRepositoryProvider).evidence(consentId);
