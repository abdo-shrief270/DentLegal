import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../library/presentation/library_providers.dart';
import '../../patients/domain/patient.dart';
import '../domain/consent_models.dart';
import 'widgets/consent_ui.dart';

/// The statuses offered by the filters, in the order of a record's life.
const searchStatuses = <ConsentStatus>[
  ConsentStatus.draft,
  ConsentStatus.awaitingPatientReview,
  ConsentStatus.awaitingSignature,
  ConsentStatus.awaitingDoctorFinalization,
  ConsentStatus.signed,
  ConsentStatus.declined,
  ConsentStatus.withdrawn,
  ConsentStatus.superseded,
];

/// The filters of the records search (§12.4) in a sheet: statuses, kinds, specialty and procedure, the created and
/// signed date ranges, general anaesthesia and the patient's age. Returns the query with the chosen filters (the text
/// and the sort are kept), or null when dismissed.
Future<ConsentQuery?> showRecordsFilterSheet(BuildContext context, ConsentQuery query) => showModalBottomSheet<ConsentQuery>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => FractionallySizedBox(heightFactor: 0.92, child: RecordsFilterSheet(initial: query)),
);

class RecordsFilterSheet extends ConsumerStatefulWidget {
  const RecordsFilterSheet({super.key, required this.initial});

  final ConsentQuery initial;

  @override
  ConsumerState<RecordsFilterSheet> createState() => _RecordsFilterSheetState();
}

class _RecordsFilterSheetState extends ConsumerState<RecordsFilterSheet> {
  late ConsentQuery _draft = widget.initial;
  late final _ageMin = TextEditingController(text: widget.initial.ageMin?.toString() ?? '');
  late final _ageMax = TextEditingController(text: widget.initial.ageMax?.toString() ?? '');
  bool _ageError = false;

  @override
  void dispose() {
    _ageMin.dispose();
    _ageMax.dispose();
    super.dispose();
  }

  void _set(ConsentQuery q) => setState(() => _draft = q);

  void _clear() {
    _ageMin.clear();
    _ageMax.clear();
    _set(ConsentQuery(q: _draft.q, patientId: _draft.patientId, sort: _draft.sort));
    setState(() => _ageError = false);
  }

  void _apply() {
    int? parse(TextEditingController c) => c.text.trim().isEmpty ? null : int.tryParse(latinDigitsOf(c.text.trim()));
    final min = parse(_ageMin);
    final max = parse(_ageMax);
    bool bad(int? v, TextEditingController c) => (c.text.trim().isNotEmpty && v == null) || (v != null && (v < 0 || v > NewPatient.maxAge));
    if (bad(min, _ageMin) || bad(max, _ageMax) || (min != null && max != null && min > max)) {
      setState(() => _ageError = true);
      return;
    }
    Navigator.pop(context, _draft.copyWith(ageMin: min, ageMax: max));
  }

  Future<void> _pickRange({required bool signed}) async {
    final now = DateTime.now();
    final from = signed ? _draft.signedFrom : _draft.createdFrom;
    final to = signed ? _draft.signedTo : _draft.createdTo;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: from == null || to == null ? null : DateTimeRange(start: from, end: to),
    );
    if (picked == null) return;
    final start = DateTime(picked.start.year, picked.start.month, picked.start.day);
    final end = DateTime(picked.end.year, picked.end.month, picked.end.day);
    _set(signed ? _draft.copyWith(signedFrom: start, signedTo: end) : _draft.copyWith(createdFrom: start, createdTo: end));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final specialties = ref.watch(specialtiesProvider).value ?? const [];
    final procedures = _draft.specialtyId == null ? null : ref.watch(specialtyProceduresProvider(_draft.specialtyId!)).value;

    return Column(
      key: const Key('search-sheet'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 4),
          child: Row(
            children: [
              Expanded(child: Text(l10n.searchSheetTitle, style: Theme.of(context).textTheme.titleLarge)),
              TextButton(key: const Key('search-sheet-clear'), onPressed: _clear, child: Text(l10n.searchClearAll)),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            children: [
              _Heading(l10n.searchStatus),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in searchStatuses)
                    FilterChip(
                      key: Key('search-status-${s.code}'),
                      label: Text(consentStatusLabel(l10n, s)),
                      selected: _draft.statuses.contains(s),
                      onSelected: (on) => _set(
                        _draft.copyWith(
                          statuses: [
                            for (final x in searchStatuses)
                              if (x == s ? on : _draft.statuses.contains(x)) x,
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              _Heading(l10n.searchKind),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final k in ConsentKind.values)
                    FilterChip(
                      key: Key('search-kind-${k.name}'),
                      label: Text(consentKindLabel(l10n, k)),
                      selected: _draft.kinds.contains(k),
                      onSelected: (on) => _set(
                        _draft.copyWith(
                          kinds: [
                            for (final x in ConsentKind.values)
                              if (x == k ? on : _draft.kinds.contains(x)) x,
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              _Heading(l10n.searchSpecialty),
              DropdownButtonFormField<String?>(
                key: ValueKey('search-specialty-${_draft.specialtyId}-${specialties.length}'),
                initialValue: _draft.specialtyId,
                isExpanded: true,
                decoration: const InputDecoration(prefixIcon: Icon(LucideIcons.stethoscope, size: 20)),
                items: [
                  DropdownMenuItem(value: null, child: Text(l10n.searchAny)),
                  for (final s in specialties)
                    DropdownMenuItem(
                      value: s.id,
                      child: Text(s.name(lang), overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => _set(_draft.copyWith(specialtyId: v, procedureId: null)),
              ),
              _Heading(l10n.searchProcedure),
              DropdownButtonFormField<String?>(
                key: ValueKey('search-procedure-${_draft.specialtyId}-${_draft.procedureId}-${procedures?.length}'),
                initialValue: _draft.procedureId,
                isExpanded: true,
                decoration: InputDecoration(
                  prefixIcon: const Icon(LucideIcons.listChecks, size: 20),
                  helperText: _draft.specialtyId == null ? l10n.searchProcedureNeedsSpecialty : null,
                ),
                items: [
                  DropdownMenuItem(value: null, child: Text(l10n.searchAny)),
                  ...?procedures?.map(
                    (e) => DropdownMenuItem(
                      value: e.$1.id,
                      child: Text(e.$1.name(lang), overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
                onChanged: _draft.specialtyId == null ? null : (v) => _set(_draft.copyWith(procedureId: v)),
              ),
              _Heading(l10n.searchCreatedRange),
              _RangeField(
                key: const Key('search-created'),
                from: _draft.createdFrom,
                to: _draft.createdTo,
                onPick: () => _pickRange(signed: false),
                onClear: () => _set(_draft.copyWith(createdFrom: null, createdTo: null)),
              ),
              _Heading(l10n.searchSignedRange),
              _RangeField(
                key: const Key('search-signed'),
                from: _draft.signedFrom,
                to: _draft.signedTo,
                onPick: () => _pickRange(signed: true),
                onClear: () => _set(_draft.copyWith(signedFrom: null, signedTo: null)),
              ),
              _Heading(l10n.searchGa),
              SegmentedButton<bool?>(
                key: const Key('search-ga'),
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: null, label: Text(l10n.searchAny)),
                  ButtonSegment(value: true, label: Text(l10n.searchGaWith, key: const Key('search-ga-with'))),
                  ButtonSegment(value: false, label: Text(l10n.searchGaWithout, key: const Key('search-ga-without'))),
                ],
                selected: {_draft.hasGa},
                onSelectionChanged: (v) => _set(_draft.copyWith(hasGa: v.single)),
              ),
              _Heading(l10n.searchAge),
              Row(
                children: [
                  Expanded(
                    child: _AgeField(key: const Key('search-age-min'), controller: _ageMin, label: l10n.searchAgeMin),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _AgeField(key: const Key('search-age-max'), controller: _ageMax, label: l10n.searchAgeMax),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _ageError ? l10n.searchAgeInvalid : l10n.searchAgeHint,
                key: _ageError ? const Key('search-age-error') : null,
                style: TextStyle(fontSize: 12.5, color: _ageError ? AppColors.red600 : AppColors.muted),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: FilledButton.icon(
              key: const Key('search-apply'),
              onPressed: _apply,
              style: FilledButton.styleFrom(backgroundColor: BrandColors.primary, minimumSize: const Size.fromHeight(48)),
              icon: const Icon(LucideIcons.listFilter, size: 18),
              label: Text(l10n.searchApply),
            ),
          ),
        ),
      ],
    );
  }
}

/// Latin digits for an age typed with Arabic-Indic ones.
String latinDigitsOf(String s) => String.fromCharCodes(s.runes.map((r) => r >= 0x0660 && r <= 0x0669 ? r - 0x0660 + 0x30 : r));

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(
      text,
      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: AppColors.ink2),
    ),
  );
}

class _RangeField extends StatelessWidget {
  const _RangeField({super.key, required this.from, required this.to, required this.onPick, required this.onClear});

  final DateTime? from;
  final DateTime? to;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final set = from != null || to != null;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onPick,
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46), alignment: AlignmentDirectional.centerStart),
            icon: const Icon(LucideIcons.calendarRange, size: 18),
            label: Text(set ? dateRangeLabel(context, from, to) : l10n.searchPickRange, overflow: TextOverflow.ellipsis),
          ),
        ),
        if (set) IconButton(tooltip: l10n.searchClearAll, onPressed: onClear, icon: const Icon(LucideIcons.x)),
      ],
    );
  }
}

/// «1 ديسمبر 2026 – 19 ديسمبر 2026», «من …» or «حتى …».
String dateRangeLabel(BuildContext context, DateTime? from, DateTime? to) {
  final l10n = AppLocalizations.of(context);
  if (from != null && to != null) {
    return from == to ? formatConsentDate(context, from) : l10n.searchRange(formatConsentDate(context, from), formatConsentDate(context, to));
  }
  if (from != null) return l10n.searchDateFrom(formatConsentDate(context, from));
  return l10n.searchDateTo(formatConsentDate(context, to));
}

class _AgeField extends StatelessWidget {
  const _AgeField({super.key, required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩]')), LengthLimitingTextInputFormatter(3)],
    decoration: InputDecoration(labelText: label, suffixIcon: const Icon(LucideIcons.cake, size: 18)),
  );
}
