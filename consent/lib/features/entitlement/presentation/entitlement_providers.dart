import 'package:dl_core/api/api_config.dart';
import 'package:dl_core/api/api_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../auth/presentation/auth_controller.dart';
import '../data/fake_entitlement_repository.dart';
import '../data/http_entitlement_repository.dart';
import '../domain/entitlement.dart';

part 'entitlement_providers.g.dart';

@Riverpod(keepAlive: true)
EntitlementRepository entitlementRepository(Ref ref) =>
    ApiConfig.useRealApi ? HttpEntitlementRepository(ref.watch(apiClientProvider)) : const FakeEntitlementRepository();

/// No automatic retries: the gate screen has a «retry» button.
Duration? _noRetry(int retryCount, Object error) => null;

/// Checked after every sign-in (and on retry); null while signed out.
@Riverpod(keepAlive: true, retry: _noRetry)
Future<Entitlement?> entitlement(Ref ref) async {
  final signedIn = ref.watch(authControllerProvider) != null;
  if (!signedIn) return null;
  return ref.read(entitlementRepositoryProvider).check();
}

/// What the router needs to know about the entitlement.
enum EntitlementStatus { checking, entitled, denied, failed }

EntitlementStatus entitlementStatusOf(AsyncValue<Entitlement?> value) {
  if (value.isLoading) return EntitlementStatus.checking;
  if (value.hasError) return EntitlementStatus.failed;
  return value.value?.entitled == true ? EntitlementStatus.entitled : EntitlementStatus.denied;
}
