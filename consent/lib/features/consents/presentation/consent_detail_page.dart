import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/section_title.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/app_localizations.dart';
import '../../lifecycle/presentation/widgets/record_lifecycle_section.dart';
import '../domain/consent_models.dart';
import 'consent_errors.dart';
import 'consent_preview_page.dart' show LinkedConsentCard;
import 'consent_providers.dart';
import 'consent_routes.dart';
import 'widgets/consent_ui.dart';

/// One record: the summary, its procedures, the answers, the linked GA record, «معاينة» while it is a draft, the
/// doctor's review once the patient signed, and after the final approval the signed file, its verification, the
/// follow-up records and the actions on a signed consent (§12, [RecordLifecycleSection]).
class ConsentDetailPage extends ConsumerWidget {
  const ConsentDetailPage({super.key, required this.consentId});

  final String consentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(consentDetailProvider(consentId));
    return ScreenGuard(
      child: Scaffold(
        appBar: AppBar(title: Text(value.value == null ? l10n.consentDetailTitle : ltr(value.value!.summary.number))),
        body: SafeArea(
          child: switch (value) {
            AsyncValue(value: final c?, isLoading: false) => _Body(consent: c),
            AsyncValue(:final error?, isLoading: false) => StateMessage(
              key: const Key('consent-detail-error'),
              icon: LucideIcons.triangleAlert,
              color: AppColors.amber600,
              title: consentErrorMessage(l10n, error),
              action: OutlinedButton(onPressed: () => ref.invalidate(consentDetailProvider(consentId)), child: Text(l10n.retry)),
            ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
        bottomNavigationBar: value.value?.summary.status == ConsentStatus.awaitingDoctorFinalization
            ? SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: FilledButton.icon(
                    key: const Key('consent-detail-review'),
                    onPressed: () => context.push(ConsentRoutes.review(consentId)),
                    icon: const Icon(LucideIcons.stamp, size: 18),
                    label: Text(l10n.signReviewButton),
                  ),
                ),
              )
            : value.value?.isDraft ?? false
            ? SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: FilledButton.icon(
                    key: const Key('consent-detail-preview'),
                    onPressed: () => context.push(ConsentRoutes.preview(consentId)),
                    icon: const Icon(LucideIcons.eye, size: 18),
                    label: Text(l10n.consentPreviewButton),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.consent});

  final Consent consent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final s = consent.summary;
    String yesNo(bool v) => v ? l10n.wizardYes : l10n.wizardNo;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          key: const Key('consent-detail'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(s.patientName, style: Theme.of(context).textTheme.titleLarge)),
                      ConsentStatusBadge(status: s.status),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(ltr(s.number), style: TextStyle(color: AppColors.muted)),
                  if (consent.usesDraftContent) ...[
                    const SizedBox(height: 8),
                    ToneBadge(l10n.consentUsesDraftContent, key: const Key('consent-detail-draft-content'), tone: Tone.amber, icon: LucideIcons.flaskConical),
                  ],
                ],
              ),
            ),
            RecordLifecycleSection(consent: consent),
            if (s.gaConsentId != null) ...[
              const SizedBox(height: 12),
              LinkedConsentCard(
                key: const Key('consent-detail-ga'),
                icon: LucideIcons.bedDouble,
                title: l10n.consentGaCardTitle,
                body: l10n.consentGaCardBody,
                onTap: () => context.push(ConsentRoutes.detail(s.gaConsentId!)),
              ),
            ],
            if (s.kind == ConsentKind.ga && s.parentId != null) ...[
              const SizedBox(height: 12),
              LinkedConsentCard(
                key: const Key('consent-detail-parent'),
                icon: LucideIcons.fileText,
                title: l10n.consentParentCardTitle,
                body: l10n.consentParentCardBody,
                onTap: () => context.push(ConsentRoutes.detail(s.parentId!)),
              ),
            ],
            SectionTitle(l10n.consentDetailSummary, icon: LucideIcons.info),
            _Rows(
              rows: [
                (LucideIcons.fileText, l10n.consentFieldKind, consentKindLabel(l10n, s.kind)),
                (LucideIcons.stethoscope, l10n.consentFieldDoctor, consent.doctorName),
                (
                  LucideIcons.building2,
                  l10n.consentFieldClinic,
                  lang == 'en' && (consent.clinicNameEn?.isNotEmpty ?? false) ? consent.clinicNameEn! : consent.clinicNameAr,
                ),
                (LucideIcons.calendar, l10n.consentFieldCreated, formatConsentDate(context, s.createdAt)),
                (LucideIcons.gitCommitVertical, l10n.consentFieldRevision, '${consent.currentRevisionNo}'),
              ],
            ),
            SectionTitle(l10n.consentDetailProcedures, icon: LucideIcons.clipboardList),
            if (consent.procedures.isEmpty)
              AppCard(
                child: Text(l10n.consentNoProcedures, style: TextStyle(color: AppColors.muted)),
              )
            else
              AppCard(
                key: const Key('consent-detail-procedures'),
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final (i, p) in consent.procedures.indexed) ...[
                      if (i > 0) Divider(height: 1, color: AppColors.line),
                      ListTile(
                        leading: CircleAvatar(
                          radius: 14,
                          backgroundColor: BrandColors.soft,
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: BrandColors.primary),
                          ),
                        ),
                        title: Text(p.name(lang), style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (p.placeholders.tooth != null) ToneBadge(l10n.consentTooth(ltr(p.placeholders.tooth!)), tone: Tone.blue),
                            if (p.placeholders.area != null) ToneBadge(l10n.consentArea(p.placeholders.area!), tone: Tone.teal),
                            if (p.versionNo != null) ToneBadge(l10n.libraryVersion(p.versionNo!), tone: Tone.gray),
                            if (p.isDraft) ToneBadge(l10n.libraryDraft, tone: Tone.amber),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            SectionTitle(l10n.consentDetailAnswers, icon: LucideIcons.listChecks),
            _Rows(
              key: const Key('consent-detail-answers'),
              rows: [
                (LucideIcons.syringe, l10n.wizardQuestionLa, yesNo(consent.localAnaesthesia)),
                (LucideIcons.scan, l10n.wizardQuestionRad, yesNo(consent.radiography)),
                (LucideIcons.bedDouble, l10n.wizardQuestionGa, yesNo(consent.gaPlanned)),
                (LucideIcons.baby, l10n.wizardQuestionMinor, yesNo(consent.isMinor)),
                (LucideIcons.columns2, l10n.consentFieldLayout, layoutLabel(l10n, consent.languageLayout)),
                (LucideIcons.scanLine, l10n.consentFieldIdentity, consent.identitySource == 'ocr' ? l10n.wizardIdentityOcr : l10n.wizardIdentityManual),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Rows extends StatelessWidget {
  const _Rows({super.key, required this.rows});

  final List<(IconData, String, String)> rows;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, (icon, label, value)) in rows.indexed) ...[
          if (i > 0) Divider(height: 1, color: AppColors.line),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Icon(icon, size: 18, color: BrandColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(label, style: TextStyle(color: AppColors.muted, fontSize: 13.5)),
                ),
                Flexible(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}
