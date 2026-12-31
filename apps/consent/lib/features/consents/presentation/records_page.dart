import 'dart:async';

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
import '../../../core/widgets/adaptive_layout.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/app_localizations.dart';
import '../../library/presentation/library_providers.dart';
import '../../patients/presentation/widgets/patient_card.dart';
import '../../wizard/presentation/wizard_routes.dart';
import '../domain/consent_models.dart';
import 'consent_detail_page.dart';
import 'consent_errors.dart';
import 'consent_providers.dart';
import 'consent_routes.dart';
import 'records_filter_sheet.dart';
import 'widgets/consent_ui.dart';

/// The records search (docs/dental-consent-api.md §12.4, plan C9.2): one search box for a consent number, a national
/// ID, a mobile, a file number or name words; the filters in a sheet, shown as removable chips; the sort; results a
/// page at a time as the list scrolls. On a wide screen the selected record opens beside the list.
class RecordsPage extends ConsumerStatefulWidget {
  const RecordsPage({super.key, this.initial = const ConsentQuery()});

  /// The search to start with.
  final ConsentQuery initial;

  /// How long typing must pause before a search is sent.
  static const debounce = Duration(milliseconds: 400);

  @override
  ConsumerState<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends ConsumerState<RecordsPage> {
  late final _search = TextEditingController(text: widget.initial.q ?? '');
  late ConsentQuery _query = widget.initial;
  Timer? _timer;

  /// The record open beside the list (wide screens only).
  String? _selected;

  @override
  void dispose() {
    _timer?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _typed(String text) {
    setState(() {});
    _timer?.cancel();
    _timer = Timer(RecordsPage.debounce, () {
      final q = latinDigitsOf(text).trim().replaceAll(RegExp(r'\s+'), ' ');
      if (mounted && q != (_query.q ?? '')) setState(() => _query = _query.copyWith(q: q.isEmpty ? null : q));
    });
  }

  void _clearText() {
    _timer?.cancel();
    _search.clear();
    setState(() => _query = _query.copyWith(q: null));
  }

  Future<void> _openFilters() async {
    final next = await showRecordsFilterSheet(context, _query);
    if (next != null && mounted) setState(() => _query = next);
  }

  void _open(ConsentSummary c) {
    if (AppLayout.isWide(context)) {
      setState(() => _selected = c.id);
    } else {
      context.push(ConsentRoutes.detail(c.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wide = AppLayout.isWide(context);
    final list = Scaffold(
      // On wide screens the rail is the way back, so no back arrow.
      appBar: AppBar(automaticallyImplyLeading: !wide, title: Text(l10n.recordsTitle)),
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
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TextField(
                key: const Key('records-search'),
                controller: _search,
                onChanged: _typed,
                textInputAction: TextInputAction.search,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  hintText: l10n.searchHint,
                  prefixIcon: const Icon(LucideIcons.search, size: 20),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(tooltip: l10n.patientClearSearch, icon: const Icon(LucideIcons.x), onPressed: _clearText),
                ),
              ),
            ),
            _Toolbar(
              query: _query,
              onFilters: _openFilters,
              onSort: (s) => setState(() => _query = _query.copyWith(sort: s)),
            ),
            _ActiveFilters(query: _query, onChanged: (q) => setState(() => _query = q)),
            Expanded(
              child: _RecordsList(
                query: _query,
                selected: wide ? _selected : null,
                onOpen: _open,
                onClear: () {
                  _search.clear();
                  setState(() => _query = ConsentQuery(sort: _query.sort));
                },
              ),
            ),
          ],
        ),
      ),
    );
    return ScreenGuard(
      child: wide
          ? TwoPane(
              list: list,
              detail: _selected == null
                  ? null
                  : DetailPane(
                      pageKey: _selected!,
                      child: ConsentDetailPage(consentId: _selected!),
                    ),
              placeholder: PanePlaceholder(icon: LucideIcons.fileSearch, text: l10n.searchSelectRecord),
            )
          : list,
    );
  }
}

/// The filters button (with how many are set) and the sort.
class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.query, required this.onFilters, required this.onSort});

  final ConsentQuery query;
  final VoidCallback onFilters;
  final ValueChanged<ConsentSort> onSort;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = query.filterCount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Row(
        children: [
          TextButton.icon(
            key: const Key('records-filters'),
            onPressed: onFilters,
            icon: Badge(
              isLabelVisible: count > 0,
              label: Text('$count', key: const Key('records-filter-count')),
              backgroundColor: BrandColors.primary,
              child: const Icon(LucideIcons.listFilter, size: 19),
            ),
            label: Text(l10n.searchFilters),
          ),
          const Spacer(),
          Flexible(
            child: PopupMenuButton<ConsentSort>(
              key: const Key('records-sort'),
              tooltip: l10n.searchSort,
              initialValue: query.sort,
              onSelected: onSort,
              itemBuilder: (_) => [
                PopupMenuItem(key: const Key('records-sort-created'), value: ConsentSort.createdAt, child: Text(l10n.searchSortCreated)),
                PopupMenuItem(key: const Key('records-sort-signed'), value: ConsentSort.signedAt, child: Text(l10n.searchSortSigned)),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.arrowDownWideNarrow, size: 18, color: BrandColors.primary),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        query.sort == ConsentSort.createdAt ? l10n.searchSortCreated : l10n.searchSortSigned,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: BrandColors.primary, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One removable chip per filter group that is set, and «مسح الكل».
class _ActiveFilters extends ConsumerWidget {
  const _ActiveFilters({required this.query, required this.onChanged});

  final ConsentQuery query;
  final ValueChanged<ConsentQuery> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (query.filterCount == 0) return const SizedBox(height: 4);
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final specialty = query.specialtyId == null
        ? null
        : (ref.watch(specialtiesProvider).value ?? const []).where((s) => s.id == query.specialtyId).firstOrNull?.name(lang);
    final procedure = query.procedureId == null || query.specialtyId == null
        ? null
        : (ref.watch(specialtyProceduresProvider(query.specialtyId!)).value ?? const []).where((p) => p.$1.id == query.procedureId).firstOrNull?.$1.name(lang);

    final chips = <(String, String, ConsentQuery)>[
      if (query.statuses.isNotEmpty)
        ('status', l10n.searchChip(l10n.searchStatus, query.statuses.map((s) => consentStatusLabel(l10n, s)).join('، ')), query.copyWith(statuses: const [])),
      if (query.kinds.isNotEmpty)
        ('kind', l10n.searchChip(l10n.searchKind, query.kinds.map((k) => consentKindLabel(l10n, k)).join('، ')), query.copyWith(kinds: const [])),
      if (query.specialtyId != null || query.procedureId != null)
        (
          'procedure',
          procedure != null ? l10n.searchChip(l10n.searchProcedure, procedure) : l10n.searchChip(l10n.searchSpecialty, specialty ?? '…'),
          query.copyWith(specialtyId: null, procedureId: null),
        ),
      if (query.createdFrom != null || query.createdTo != null)
        (
          'created',
          l10n.searchChip(l10n.searchCreatedRange, dateRangeLabel(context, query.createdFrom, query.createdTo)),
          query.copyWith(createdFrom: null, createdTo: null),
        ),
      if (query.signedFrom != null || query.signedTo != null)
        (
          'signed',
          l10n.searchChip(l10n.searchSignedRange, dateRangeLabel(context, query.signedFrom, query.signedTo)),
          query.copyWith(signedFrom: null, signedTo: null),
        ),
      if (query.hasGa != null) ('ga', query.hasGa! ? l10n.searchGaWith : l10n.searchGaWithout, query.copyWith(hasGa: null)),
      if (query.ageMin != null || query.ageMax != null)
        (
          'age',
          l10n.searchChip(
            l10n.searchAge,
            query.ageMin != null && query.ageMax != null
                ? l10n.searchAgeRange(query.ageMin!, query.ageMax!)
                : query.ageMin != null
                ? l10n.searchAgeFrom(query.ageMin!)
                : l10n.searchAgeTo(query.ageMax!),
          ),
          query.copyWith(ageMin: null, ageMax: null),
        ),
    ];
    return SizedBox(
      height: 48,
      child: ListView(
        key: const Key('records-chips'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: [
          for (final (id, label, without) in chips)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: InputChip(
                key: Key('records-chip-$id'),
                label: Text(label),
                onDeleted: () => onChanged(without),
                deleteButtonTooltipMessage: l10n.searchClearAll,
              ),
            ),
          TextButton(
            key: const Key('records-chips-clear'),
            onPressed: () => onChanged(ConsentQuery(q: query.q, sort: query.sort)),
            child: Text(l10n.searchClearAll),
          ),
        ],
      ),
    );
  }
}

class _RecordsList extends ConsumerWidget {
  const _RecordsList({required this.query, required this.selected, required this.onOpen, required this.onClear});

  final ConsentQuery query;
  final String? selected;
  final ValueChanged<ConsentSummary> onOpen;
  final VoidCallback onClear;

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
                icon: accessErrorMessage(l10n, error) == null ? LucideIcons.triangleAlert : LucideIcons.lock,
                color: AppColors.amber600,
                title: consentErrorKind(error) == ConsentErrorKind.unexpected ? l10n.recordsError : consentErrorMessage(l10n, error),
                action: OutlinedButton(onPressed: () => ref.invalidate(consentListProvider(query)), child: Text(l10n.retry)),
              ),
      AsyncValue(value: final data?, isLoading: false) when data.items.isEmpty =>
        query.isNarrowed
            ? StateMessage(
                key: const Key('records-no-match'),
                icon: LucideIcons.searchX,
                title: l10n.searchNoResultsTitle,
                body: l10n.searchNoResultsBody,
                action: OutlinedButton(key: const Key('records-no-match-clear'), onPressed: onClear, child: Text(l10n.searchClearAll)),
              )
            : StateMessage(key: const Key('records-empty'), icon: LucideIcons.archive, title: l10n.recordsEmptyTitle, body: l10n.recordsEmptyBody),
      AsyncValue(value: final data?, isLoading: false) => _Loaded(query: query, data: data, selected: selected, onOpen: onOpen),
      _ => const Center(key: Key('records-loading'), child: CircularProgressIndicator()),
    };
  }
}

/// The results, asking for the next page when the end comes near (and with a button, if that fails or the list is
/// too short to scroll).
class _Loaded extends ConsumerWidget {
  const _Loaded({required this.query, required this.data, required this.selected, required this.onOpen});

  final ConsentQuery query;
  final ConsentListState data;
  final String? selected;
  final ValueChanged<ConsentSummary> onOpen;

  /// How close to the end (in pixels) the next page is asked for.
  static const prefetch = 600.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(consentListProvider(query).notifier);
    final items = data.items;
    final footer = data.hasMore || data.moreError != null;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (data.hasMore && !data.loadingMore && data.moreError == null && n.metrics.extentAfter < prefetch) notifier.loadMore();
        return false;
      },
      child: RefreshIndicator(
        onRefresh: () => ref.refresh(consentListProvider(query).future),
        child: ListView.separated(
          key: const Key('records-list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
          itemCount: items.length + (footer ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            if (i < items.length) {
              final c = items[i];
              return ConsentRow(consent: c, selected: c.id == selected, onTap: () => onOpen(c));
            }
            return Center(
              child: data.loadingMore
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(key: Key('records-loading-more')),
                    )
                  : Column(
                      children: [
                        if (data.moreError != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(consentErrorMessage(l10n, data.moreError!), style: TextStyle(color: AppColors.red600)),
                          ),
                        OutlinedButton.icon(
                          key: const Key('records-load-more'),
                          onPressed: notifier.loadMore,
                          icon: const Icon(LucideIcons.chevronsDown, size: 18),
                          label: Text(data.moreError != null ? l10n.retry : l10n.recordsLoadMore),
                        ),
                      ],
                    ),
            );
          },
        ),
      ),
    );
  }
}

/// A record in a list: patient (or kind), number, status, kind, created and signed dates, and a mark when it is linked
/// to a GA consent. [onTap] defaults to opening the record's page.
class ConsentRow extends StatelessWidget {
  const ConsentRow({super.key, required this.consent, this.showPatient = true, this.onTap, this.selected = false});

  final ConsentSummary consent;
  final bool showPatient;
  final VoidCallback? onTap;

  /// Shown beside the list (two panes).
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final small = TextStyle(fontSize: 12, color: AppColors.muted);
    return Semantics(
      button: true,
      selected: selected,
      child: AppCard(
        key: Key('records-row-${consent.id}'),
        color: selected ? BrandColors.soft : null,
        borderColor: selected ? BrandColors.primary : null,
        onTap: onTap ?? () => context.push(ConsentRoutes.detail(consent.id)),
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
                      if (consent.createdAt != null)
                        Text(l10n.searchCreatedOn(formatConsentDate(context, consent.createdAt)), key: const Key('records-created'), style: small),
                      if (consent.signedAt != null)
                        Text(
                          l10n.searchSignedOn(formatConsentDate(context, consent.signedAt)),
                          key: const Key('records-signed'),
                          style: small.copyWith(color: AppColors.green600),
                        ),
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
