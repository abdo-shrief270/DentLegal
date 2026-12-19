import 'package:dl_core/api/api_config.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../clinics/presentation/clinic_providers.dart';
import '../../patients/data/fake_patient_repository.dart';
import '../../patients/presentation/patient_providers.dart';
import '../data/fake_consent_repository.dart';
import '../data/http_consent_repository.dart';
import '../domain/consent_models.dart';

part 'consent_providers.g.dart';

@Riverpod(keepAlive: true)
ConsentRepository consentRepository(Ref ref) {
  if (ApiConfig.useRealApi) return HttpConsentRepository(ref.watch(dcApiClientProvider));
  return FakeConsentRepository(
    patient: (id) => ref.read(patientRepositoryProvider).get(id),
    history: true,
    patientIdsFor: (q) async => {for (final p in await ref.read(patientRepositoryProvider).search(q)) p.id},
    nationalIdOf: (id) => switch (ref.read(patientRepositoryProvider)) {
      final FakePatientRepository fake => fake.nationalIdOf(id),
      _ => null,
    },
    scope: () {
      final scope = ref.read(clinicScopeProvider);
      final clinic = scope?.clinic;
      final logo = clinic?.activeLogo;
      return (
        clinicId: clinic?.id ?? 'c-demo',
        clinicNameAr: clinic?.nameAr ?? 'عيادة تجريبية',
        clinicNameEn: clinic?.nameEn,
        logo: logo == null ? null : HeaderLogo(url: logo.url, heightMm: clinic!.logoMaxHeightMm.toDouble()),
        doctorId: scope?.doctor?.id ?? 'u-demo',
        doctorName: scope?.doctor?.name ?? '',
        licenceNo: null,
      );
    },
  );
}

Duration? _noRetry(int retryCount, Object error) => null;

/// One record. Not kept once its screens are gone (no patient data cached on the device, plan §9.4).
@Riverpod(retry: _noRetry)
Future<Consent> consentDetail(Ref ref, String id) => ref.watch(consentRepositoryProvider).get(id);

/// The composed document; each load records a `preview_opened` event on the server.
@Riverpod(retry: _noRetry)
Future<ConsentDocument> consentPreview(Ref ref, String id) => ref.watch(consentRepositoryProvider).preview(id);

/// A patient's records on the patient page (`GET /dc/patients/{patient}/consents`), newest first.
@Riverpod(retry: _noRetry)
Future<List<ConsentSummary>> patientConsents(Ref ref, String patientId) => ref.watch(consentRepositoryProvider).patientConsents(patientId);

/// What a records list holds: the pages loaded so far, the next cursor, and the state of loading more.
class ConsentListState {
  const ConsentListState({required this.items, this.nextCursor, this.loadingMore = false, this.moreError});

  final List<ConsentSummary> items;
  final String? nextCursor;
  final bool loadingMore;
  final Object? moreError;

  bool get hasMore => nextCursor != null;

  ConsentListState copyWith({List<ConsentSummary>? items, String? nextCursor, bool clearCursor = false, bool? loadingMore, Object? moreError}) =>
      ConsentListState(
        items: items ?? this.items,
        nextCursor: clearCursor ? null : nextCursor ?? this.nextCursor,
        loadingMore: loadingMore ?? this.loadingMore,
        moreError: moreError,
      );
}

/// `GET /dc/consents` for [query], following `meta.next_cursor` one page at a time.
@Riverpod(retry: _noRetry)
class ConsentList extends _$ConsentList {
  @override
  Future<ConsentListState> build(ConsentQuery query) async {
    final page = await ref.watch(consentRepositoryProvider).list(query);
    return ConsentListState(items: page.items, nextCursor: page.nextCursor);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(current.copyWith(loadingMore: true, nextCursor: current.nextCursor));
    try {
      final page = await ref.read(consentRepositoryProvider).list(query, cursor: current.nextCursor);
      if (!ref.mounted) return;
      state = AsyncData(ConsentListState(items: [...current.items, ...page.items], nextCursor: page.nextCursor));
    } on Object catch (e) {
      if (!ref.mounted) return;
      state = AsyncData(current.copyWith(loadingMore: false, moreError: e, nextCursor: current.nextCursor));
    }
  }
}
