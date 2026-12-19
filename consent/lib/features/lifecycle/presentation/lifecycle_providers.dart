import 'package:dl_core/api/api_config.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../clinics/presentation/clinic_providers.dart';
import '../../consents/data/fake_consent_repository.dart';
import '../../consents/domain/consent_models.dart';
import '../../consents/presentation/consent_providers.dart';
import '../data/fake_lifecycle_repository.dart';
import '../data/http_lifecycle_repository.dart';
import '../domain/lifecycle_models.dart';
import 'file_opener.dart';

part 'lifecycle_providers.g.dart';

/// The §12 routes after signing: the HTTP API, or in fake mode the fake records (which must then be the fake).
@Riverpod(keepAlive: true)
ConsentLifecycleRepository lifecycleRepository(Ref ref) {
  if (ApiConfig.useRealApi) return HttpLifecycleRepository(ref.watch(dcApiClientProvider));
  return FakeLifecycleRepository(
    consents: ref.watch(consentRepositoryProvider) as FakeConsentRepository,
    isDoctor: () => !(ref.read(authControllerProvider)?.isStaff ?? false),
  );
}

/// Opens or shares a downloaded file. Overridden in tests.
@Riverpod(keepAlive: true)
FileOpener fileOpener(Ref ref) => const PlatformFileOpener();

Duration? _noRetry(int retryCount, Object error) => null;

/// `GET …/document`: the text of any status, without a preview event; the snapshot once signed. Not kept once the
/// screen is gone.
@Riverpod(retry: _noRetry)
Future<ConsentDocument> consentDocument(Ref ref, String consentId) => ref.watch(lifecycleRepositoryProvider).document(consentId);

/// `GET …/verification`: the stored PDF hashed again on the server, each time it is asked.
@Riverpod(retry: _noRetry)
Future<ConsentVerification> consentVerification(Ref ref, String consentId) => ref.watch(lifecycleRepositoryProvider).verification(consentId);
