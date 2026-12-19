import 'dart:async';

import 'package:dl_core/connectivity/connectivity.dart';
import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/access_errors.dart';
import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/app_localizations.dart';
import '../../ocr/presentation/ocr_flow_page.dart';
import '../domain/patient.dart';
import '../domain/patient_query.dart';
import 'patient_providers.dart';
import 'patient_routes.dart';
import 'widgets/patient_card.dart';

/// «قراءة ورقة الفحص»: the examination-sheet flow, then the patient it created or linked.
Future<void> readExamSheet(BuildContext context) async {
  final result = await captureIdentity(context);
  if (result == null || !context.mounted) return;
  context.push(PatientRoutes.patient(result.patientId));
}

/// Patient records: one search field that tells a mobile number (`05…`), a national ID (10 digits), a file number and
/// name words apart.
class PatientSearchPage extends ConsumerStatefulWidget {
  const PatientSearchPage({super.key});

  /// How long typing must pause before a search is sent.
  static const debounce = Duration(milliseconds: 400);

  @override
  ConsumerState<PatientSearchPage> createState() => _PatientSearchPageState();
}

class _PatientSearchPageState extends ConsumerState<PatientSearchPage> {
  final _field = TextEditingController();
  Timer? _timer;

  /// What the field holds now (shown as the detected type at once) and what was last searched (after the pause).
  PatientQuery _typed = PatientQuery.parse('');
  PatientQuery _query = PatientQuery.parse('');

  @override
  void dispose() {
    _timer?.cancel();
    _field.dispose();
    super.dispose();
  }

  void _changed(String text) {
    final parsed = PatientQuery.parse(text);
    setState(() => _typed = parsed);
    _timer?.cancel();
    if (!parsed.searchable) {
      setState(() => _query = parsed);
      return;
    }
    _timer = Timer(PatientSearchPage.debounce, () {
      if (mounted) setState(() => _query = parsed);
    });
  }

  void _clear() {
    _field.clear();
    _changed('');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ScreenGuard(
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.sectionPatients),
          actions: [
            IconButton(
              key: const Key('patient-ocr'),
              tooltip: l10n.ocrScanAction,
              onPressed: () => readExamSheet(context),
              icon: const Icon(LucideIcons.scanText),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          key: const Key('patient-add'),
          onPressed: () => context.push(PatientRoutes.add),
          icon: const Icon(LucideIcons.userPlus),
          label: Text(l10n.patientAdd),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: TextField(
                  key: const Key('patient-search'),
                  controller: _field,
                  onChanged: _changed,
                  textInputAction: TextInputAction.search,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    hintText: l10n.patientSearchHint,
                    prefixIcon: const Icon(LucideIcons.search, size: 20),
                    suffixIcon: _field.text.isEmpty ? null : IconButton(tooltip: l10n.patientClearSearch, icon: const Icon(LucideIcons.x), onPressed: _clear),
                  ),
                ),
              ),
              _DetectedType(query: _typed),
              Expanded(child: _Results(query: _query)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetectedType extends StatelessWidget {
  const _DetectedType({required this.query});

  final PatientQuery query;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (icon, label) = switch (query.type) {
      PatientQueryType.mobile => (LucideIcons.smartphone, l10n.cr1SearchByMobile),
      PatientQueryType.nationalId => (LucideIcons.idCard, l10n.patientSearchByNationalId),
      PatientQueryType.fileNo => (LucideIcons.folderOpen, l10n.patientSearchByFileNo),
      PatientQueryType.name || PatientQueryType.tooShort => (LucideIcons.user, l10n.patientSearchByName),
      PatientQueryType.empty => (null, null),
    };
    return SizedBox(
      height: 30,
      child: label == null
          ? null
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Icon(icon, size: 14, color: BrandColors.primary),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    key: Key('patient-detected-${query.type.name}'),
                    style: TextStyle(fontSize: 12.5, color: BrandColors.primary),
                  ),
                ],
              ),
            ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({required this.query});

  final PatientQuery query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final online = ref.watch(onlineProvider).value ?? true;

    Widget offline() => StateMessage(
      key: const Key('patient-search-offline'),
      icon: LucideIcons.wifiOff,
      title: l10n.patientOfflineTitle,
      body: l10n.patientOfflineBody,
      color: AppColors.amber600,
    );

    switch (query.type) {
      case PatientQueryType.empty:
        return StateMessage(
          key: const Key('patient-search-idle'),
          icon: LucideIcons.search,
          title: l10n.patientSearchIdleTitle,
          body: l10n.patientSearchIdleBody,
          action: OutlinedButton.icon(
            key: const Key('patient-ocr-idle'),
            onPressed: () => readExamSheet(context),
            icon: const Icon(LucideIcons.scanText, size: 18),
            label: Text(l10n.ocrScanAction),
          ),
        );
      case PatientQueryType.tooShort:
        return StateMessage(key: const Key('patient-search-too-short'), icon: LucideIcons.type, title: l10n.patientSearchTooShort);
      case PatientQueryType.mobile || PatientQueryType.nationalId || PatientQueryType.fileNo || PatientQueryType.name:
        break;
    }
    if (!online) return offline();

    final results = ref.watch(patientSearchProvider(query.value));
    return switch (results) {
      AsyncValue(:final error?, isLoading: false) =>
        isOfflineError(error)
            ? offline()
            : StateMessage(
                key: const Key('patient-search-error'),
                icon: accessErrorMessage(l10n, error) == null ? LucideIcons.triangleAlert : LucideIcons.lock,
                color: AppColors.amber600,
                title: accessErrorMessage(l10n, error) ?? l10n.patientSearchErrorTitle,
                action: OutlinedButton(onPressed: () => ref.invalidate(patientSearchProvider(query.value)), child: Text(l10n.retry)),
              ),
      AsyncValue(value: final list?, isLoading: false) when list.isEmpty => StateMessage(
        key: const Key('patient-search-empty'),
        icon: LucideIcons.userSearch,
        title: l10n.patientSearchEmptyTitle,
        body: l10n.patientSearchEmptyBody,
        action: OutlinedButton.icon(
          onPressed: () => context.push(PatientRoutes.add, extra: _prefill(query)),
          icon: const Icon(LucideIcons.userPlus, size: 18),
          label: Text(l10n.patientAdd),
        ),
      ),
      AsyncValue(value: final list?, isLoading: false) => _List(patients: list),
      _ => const Center(key: Key('patient-search-loading'), child: CircularProgressIndicator()),
    };
  }

  /// What was searched, carried into the add form.
  static NewPatient _prefill(PatientQuery q) => switch (q.type) {
    PatientQueryType.mobile => NewPatient(fullName: '', mobile: q.value),
    PatientQueryType.nationalId => NewPatient(fullName: '', nationalId: q.value),
    PatientQueryType.fileNo => NewPatient(fullName: '', fileNo: q.value),
    _ => NewPatient(fullName: q.value),
  };
}

class _List extends StatelessWidget {
  const _List({required this.patients});

  final List<Patient> patients;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView.separated(
      key: const Key('patient-search-results'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      itemCount: patients.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Text(l10n.patientResultsCount(patients.length), style: TextStyle(color: AppColors.muted, fontSize: 12.5));
        }
        final p = patients[i - 1];
        return PatientCard(patient: p, onTap: () => context.push(PatientRoutes.patient(p.id)));
      },
    );
  }
}
