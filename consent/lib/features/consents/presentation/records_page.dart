import 'package:dl_core/connectivity/connectivity.dart';
import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/access_errors.dart';
import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/app_localizations.dart';
import '../../patients/presentation/widgets/patient_card.dart';
import '../../wizard/presentation/wizard_routes.dart';
import '../domain/consent_models.dart';
import 'consent_errors.dart';
import 'consent_providers.dart';
import 'consent_routes.dart';
import 'widgets/consent_ui.dart';

/// The status filters of the records list. Only drafts exist in this phase; the others are ready for the signing
/// phase and come back empty.
const recordsStatusFilters = <ConsentStatus?>[
  null,
  ConsentStatus.draft,
  ConsentStatus.awaitingPatientReview,
  ConsentStatus.awaitingDoctorFinalization,
  ConsentStatus.signed,
  ConsentStatus.declined,
];

/// Records only match [query] when the patient's name (or the number) contains every word of it. Client-side, over
/// the pages loaded.
List<ConsentSummary> filterRecords(List<ConsentSummary> items, String query) {
  final words = query.trim().toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return items;
  return [
    for (final c in items)
      if (words.every((w) => c.patientName.toLowerCase().contains(w) || c.number.toLowerCase().contains(w))) c,
  ];
}

/// Consent records (`GET /dc/consents`): status filters, a search by patient name over the loaded pages, and more
/// pages on demand.
class RecordsPage extends ConsumerStatefulWidget {
  const RecordsPage({super.key});

  @override
  ConsumerState<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends ConsumerState<RecordsPage> {
  final _search = TextEditingController();
  ConsentStatus? _status;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final query = ConsentQuery(status: _status);
    return ScreenGuard(
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.recordsTitle)),
        floatingActionButton: FloatingActionButton.extended(
          key: const Key('records-new'),
          onPressed: () => context.push(WizardRoutes.start),
          icon: const Icon(LucideIcons.filePlus2),
          label: Text(l10n.recordsNew),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: TextField(
                  key: const Key('records-search'),
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    hintText: l10n.recordsSearchHint,
                    prefixIcon: const Icon(LucideIcons.search, size: 20),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(tooltip: l10n.patientClearSearch, icon: const Icon(LucideIcons.x), onPressed: () => setState(_search.clear)),
                  ),
                ),
              ),
              SizedBox(
                height: 48,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(
                    children: [
                      for (final s in recordsStatusFilters)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ChoiceChip(
                            key: Key('records-filter-${s?.code ?? 'all'}'),
                            label: Text(s == null ? l10n.recordsFilterAll : consentStatusLabel(l10n, s)),
                            selected: _status == s,
                            onSelected: (_) => setState(() => _status = s),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: _RecordsList(query: query, search: _search.text),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordsList extends ConsumerWidget {
  const _RecordsList({required this.query, required this.search});

  final ConsentQuery query;
  final String search;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final online = ref.watch(onlineProvider).value ?? true;

    Widget offline() => StateMessage(
      key: const Key('records-offline'),
      icon: LucideIcons.wifiOff,
      color: AppColors.amber600,
      title: l10n.recordsOfflineTitle,
      body: l10n.recordsOfflineBody,
      action: OutlinedButton(onPressed: () => ref.invalidate(consentListProvider(query)), child: Text(l10n.retry)),
    );

    // No list without a connection (records are not kept on the device).
    if (!online) return offline();
    final value = ref.watch(consentListProvider(query));
    return switch (value) {
      AsyncValue(:final error?, isLoading: false) when value.value == null =>
        isOfflineError(error)
            ? offline()
            : StateMessage(
                key: const Key('records-error'),
                icon: LucideIcons.triangleAlert,
                color: AppColors.amber600,
                title: consentErrorKind(error) == ConsentErrorKind.unexpected ? l10n.recordsError : consentErrorMessage(l10n, error),
                action: OutlinedButton(onPressed: () => ref.invalidate(consentListProvider(query)), child: Text(l10n.retry)),
              ),
      AsyncValue(value: final data?) when data.items.isEmpty => StateMessage(
        key: const Key('records-empty'),
        icon: LucideIcons.archive,
        title: query.status == null ? l10n.recordsEmptyTitle : l10n.recordsEmptyFiltered,
        body: query.status == null ? l10n.recordsEmptyBody : null,
      ),
      AsyncValue(value: final data?) => _Loaded(query: query, data: data, search: search),
      _ => const Center(key: Key('records-loading'), child: CircularProgressIndicator()),
    };
  }
}

class _Loaded extends ConsumerWidget {
  const _Loaded({required this.query, required this.data, required this.search});

  final ConsentQuery query;
  final ConsentListState data;
  final String search;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final shown = filterRecords(data.items, search);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(consentListProvider(query).future),
      child: ListView(
        key: const Key('records-list'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        children: [
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                l10n.recordsNoMatch,
                key: const Key('records-no-match'),
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted),
              ),
            ),
          for (final c in shown) ...[ConsentRow(consent: c), const SizedBox(height: 10)],
          if (data.hasMore || data.moreError != null)
            Center(
              child: data.loadingMore
                  ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())
                  : Column(
                      children: [
                        if (data.moreError != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(consentErrorMessage(l10n, data.moreError!), style: TextStyle(color: AppColors.red600)),
                          ),
                        OutlinedButton.icon(
                          key: const Key('records-load-more'),
                          onPressed: () => ref.read(consentListProvider(query).notifier).loadMore(),
                          icon: const Icon(LucideIcons.chevronsDown, size: 18),
                          label: Text(l10n.recordsLoadMore),
                        ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

/// A record in a list: number, patient, status, date, and a mark when it is linked to a GA consent.
class ConsentRow extends StatelessWidget {
  const ConsentRow({super.key, required this.consent, this.showPatient = true});

  final ConsentSummary consent;
  final bool showPatient;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      button: true,
      child: AppCard(
        key: Key('records-row-${consent.id}'),
        onTap: () => context.push(ConsentRoutes.detail(consent.id)),
        child: Row(
          children: [
            if (showPatient) PatientAvatar(name: consent.patientName) else _KindIcon(kind: consent.kind),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          showPatient ? consent.patientName : consentKindLabel(l10n, consent.kind),
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (consent.hasGaLink) ...[
                        const SizedBox(width: 6),
                        Tooltip(
                          message: l10n.recordsGaLink,
                          child: Icon(LucideIcons.bedDouble, key: const Key('records-ga-icon'), size: 16, color: AppColors.violet600),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    ltr(consent.number),
                    style: TextStyle(fontSize: 12.5, color: AppColors.muted, fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ConsentStatusBadge(status: consent.status),
                      if (showPatient && consent.kind != ConsentKind.treatment)
                        Text(consentKindLabel(l10n, consent.kind), style: TextStyle(fontSize: 12, color: AppColors.violet600)),
                      Text(formatConsentDate(context, consent.createdAt), style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    ],
                  ),
                ],
              ),
            ),
            Icon(rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight, color: AppColors.faint),
          ],
        ),
      ),
    );
  }
}

class _KindIcon extends StatelessWidget {
  const _KindIcon({required this.kind});

  final ConsentKind kind;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 20,
    backgroundColor: kind == ConsentKind.ga ? AppColors.violet50 : BrandColors.soft,
    child: Icon(
      kind == ConsentKind.ga ? LucideIcons.bedDouble : LucideIcons.fileText,
      size: 19,
      color: kind == ConsentKind.ga ? AppColors.violet600 : BrandColors.primary,
    ),
  );
}
