import 'package:flutter_riverpod/flutter_riverpod.dart' show WidgetRef;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../domain/clinic_models.dart';
import 'clinic_providers.dart';

part 'clinic_data_providers.g.dart';

/// The management screens' data, per clinic; reloaded after each change.
@riverpod
Future<Clinic> clinicDetails(Ref ref, String clinicId) => ref.watch(clinicRepositoryProvider).clinic(clinicId);

@riverpod
Future<ClinicBranding> clinicBranding(Ref ref, String clinicId) => ref.watch(clinicRepositoryProvider).branding(clinicId);

@riverpod
Future<List<ClinicMember>> clinicMembers(Ref ref, String clinicId) => ref.watch(clinicRepositoryProvider).members(clinicId);

@riverpod
Future<List<StaffGrant>> clinicGrants(Ref ref, String clinicId) => ref.watch(clinicRepositoryProvider).grants(clinicId);

/// After a change to a clinic's details or logo: its screens and the context (names, logo, role) reload. The
/// context refresh keeps its current value, so the app stays where it is.
void refreshClinic(WidgetRef ref, String clinicId) {
  ref
    ..invalidate(clinicDetailsProvider(clinicId))
    ..invalidate(clinicBrandingProvider(clinicId))
    ..invalidate(clinicContextProvider);
}
