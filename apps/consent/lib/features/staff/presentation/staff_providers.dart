import 'package:dl_core/api/api_config.dart';
import 'package:dl_core/api/api_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../clinics/presentation/clinic_providers.dart';
import '../data/fake_staff_activation_repository.dart';
import '../data/http_staff_activation_repository.dart';
import '../domain/staff_activation_repository.dart';

part 'staff_providers.g.dart';

@Riverpod(keepAlive: true)
StaffActivationRepository staffActivationRepository(Ref ref) => ApiConfig.useRealApi
    ? HttpStaffActivationRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider))
    : FakeStaffActivationRepository(ref.watch(fakeClinicStoreProvider));
