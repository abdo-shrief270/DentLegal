import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/access_errors.dart';
import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/library_models.dart';
import 'library_providers.dart';
import 'widgets/template_body_view.dart';

/// One template, read-only: its current version with every section in Arabic and English. Side by side on a tablet
/// (with a toggle back to stacked), stacked on a phone. A draft carries a badge, a banner and a watermark.
class TemplatePage extends ConsumerStatefulWidget {
  const TemplatePage({super.key, required this.templateId});

  final String templateId;

  /// The width from which both languages fit side by side.
  static const sideBySideMinWidth = 720.0;

  @override
  ConsumerState<TemplatePage> createState() => _TemplatePageState();
}

class _TemplatePageState extends ConsumerState<TemplatePage> {
  /// Null until the reader chooses: then the template's own layout applies.
  bool? _sideBySide;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final value = ref.watch(templateDetailProvider(widget.templateId));
    final detail = value.value;
    return Scaffold(
      appBar: AppBar(title: Text(detail?.summary.title(lang) ?? l10n.sectionTemplates, overflow: TextOverflow.ellipsis)),
      body: SafeArea(
        child: switch (value) {
          AsyncValue(value: final TemplateDetail d, isLoading: false) => LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= TemplatePage.sideBySideMinWidth;
              return _Body(detail: d, wide: wide, sideBySide: wide && (_sideBySide ?? d.version.sideBySide), onLayout: (v) => setState(() => _sideBySide = v));
            },
          ),
          AsyncValue(error: final error?, isLoading: false) => StateMessage(
            key: const Key('library-error'),
            icon: error is ApiError && error.code == 'template_not_published' ? LucideIcons.fileClock : LucideIcons.triangleAlert,
            color: AppColors.amber600,
            title: error is ApiError && error.code == 'template_not_published'
                ? l10n.libraryNotPublished
                : accessErrorMessage(l10n, error) ?? l10n.libraryLoadError,
            action: OutlinedButton(onPressed: () => ref.invalidate(templateDetailProvider(widget.templateId)), child: Text(l10n.retry)),
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.detail, required this.wide, required this.sideBySide, required this.onLayout});

  final TemplateDetail detail;
  final bool wide;
  final bool sideBySide;
  final ValueChanged<bool> onLayout;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final s = detail.summary;
    final v = detail.version;
    final draft = s.isDraft || v.isDraft;
    final list = ListView(
      key: const Key('library-template'),
      padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
      children: [
        if (draft) ...[const _DraftBanner(), const SizedBox(height: 12)],
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Directionality(
                textDirection: TextDirection.rtl,
                child: Text(s.titleAr, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 2),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(s.titleEn, style: TextStyle(fontSize: 15, color: AppColors.ink2)),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ToneBadge(l10n.libraryVersion(v.versionNo), key: const Key('library-version'), tone: Tone.blue, icon: LucideIcons.gitCommitVertical),
                  if (draft) ToneBadge(l10n.libraryDraft, key: const Key('library-draft-badge'), tone: Tone.amber, icon: LucideIcons.flaskConical),
                  if (s.isGa) ToneBadge(l10n.libraryKindGa, tone: Tone.red, icon: LucideIcons.bedDouble),
                  ToneBadge(s.code, tone: Tone.gray, icon: LucideIcons.hash),
                  if (!draft && v.approvedOn != null) ToneBadge(l10n.libraryApprovedOn(ltr(v.approvedOn!)), tone: Tone.green, icon: LucideIcons.badgeCheck),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (wide)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: SegmentedButton<bool>(
              key: const Key('library-layout-toggle'),
              segments: [
                ButtonSegment(value: true, icon: const Icon(LucideIcons.columns2, size: 18), label: Text(l10n.librarySideBySide)),
                ButtonSegment(value: false, icon: const Icon(LucideIcons.rows2, size: 18), label: Text(l10n.libraryStacked)),
              ],
              selected: {sideBySide},
              onSelectionChanged: (v) => onLayout(v.first),
            ),
          ),
        const SizedBox(height: 6),
        for (final section in v.sections) ...[_SectionCard(section: section, sideBySide: sideBySide), const SizedBox(height: 10)],
      ],
    );
    if (!draft) return list;
    return Stack(
      children: [
        list,
        const Positioned.fill(child: IgnorePointer(child: _Watermark())),
      ],
    );
  }
}

class _DraftBanner extends StatelessWidget {
  const _DraftBanner();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      key: const Key('library-draft-banner'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.amber50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.amberLine, width: 1.4),
      ),
      child: CustomPaint(
        painter: _StripesPainter(AppColors.amberLine.withValues(alpha: 0.45)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(LucideIcons.flaskConical, color: AppColors.amberInk),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.libraryDraftBanner,
                      style: TextStyle(color: AppColors.amberInk, fontWeight: FontWeight.w800, letterSpacing: 0.2),
                    ),
                    const SizedBox(height: 2),
                    Text(l10n.libraryDraftBannerBody, style: TextStyle(color: AppColors.amberInk, fontSize: 12.5)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Diagonal hazard stripes behind the draft banner.
class _StripesPainter extends CustomPainter {
  _StripesPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 7;
    for (var x = -size.height; x < size.width; x += 22) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_StripesPainter old) => old.color != color;
}

/// A faint diagonal «مسودة · DRAFT» across the page.
class _Watermark extends StatelessWidget {
  const _Watermark();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Center(
      key: const Key('library-draft-watermark'),
      child: Transform.rotate(
        angle: -0.45,
        child: Text(
          AppLocalizations.of(context).libraryWatermark,
          textDirection: TextDirection.rtl,
          style: TextStyle(fontSize: 56, fontWeight: FontWeight.w800, color: AppColors.amber600.withValues(alpha: 0.10)),
        ),
      ),
    ),
  );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section, required this.sideBySide});

  final TemplateSection section;
  final bool sideBySide;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ar = _LanguageBlock(languageCode: 'ar', label: l10n.libraryArabic, source: section.bodyAr);
    final en = _LanguageBlock(languageCode: 'en', label: l10n.libraryEnglish, source: section.bodyEn);
    final (policyIcon, policyLabel) = switch (section.editPolicy) {
      EditPolicy.locked => (LucideIcons.lock, l10n.libraryPolicyLocked),
      EditPolicy.editable => (LucideIcons.pencil, l10n.libraryPolicyEditable),
      EditPolicy.additionOnly => (LucideIcons.listPlus, l10n.libraryPolicyAdditionOnly),
      EditPolicy.deletionRestricted => (LucideIcons.shieldMinus, l10n.libraryPolicyDeletionRestricted),
      EditPolicy.other => (LucideIcons.circleHelp, l10n.libraryPolicyOther),
    };
    return AppCard(
      key: Key('library-section-${section.id}'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: BrandColors.soft,
                child: Text(
                  '${section.ordinal}',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: BrandColors.primary),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(sectionTypeLabel(l10n, section.sectionType), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    if (section.condition == SectionCondition.localAnaesthesia)
                      ToneBadge(l10n.libraryLaBadge, key: const Key('library-condition-la'), tone: Tone.violet, icon: LucideIcons.syringe),
                    if (section.condition == SectionCondition.radiography)
                      ToneBadge(l10n.libraryRadiographyBadge, key: const Key('library-condition-radiography'), tone: Tone.teal, icon: LucideIcons.scan),
                    if (section.condition == SectionCondition.minor)
                      ToneBadge(l10n.libraryMinorBadge, key: const Key('library-condition-minor'), tone: Tone.gold, icon: LucideIcons.baby),
                    if (section.mandatory) ToneBadge(l10n.libraryMandatory, tone: Tone.gray),
                  ],
                ),
              ),
              Tooltip(
                message: policyLabel,
                child: Semantics(
                  label: policyLabel,
                  child: Container(
                    key: Key('library-policy-${section.editPolicy.name}'),
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: AppColors.bg2, borderRadius: BorderRadius.circular(10)),
                    child: Icon(policyIcon, size: 17, color: AppColors.ink2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (sideBySide)
            Row(
              key: const Key('library-side-by-side'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: ar),
                Container(width: 1, height: 1, margin: const EdgeInsets.symmetric(horizontal: 12)),
                Expanded(child: en),
              ],
            )
          else
            Column(
              key: const Key('library-stacked'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ar,
                Divider(height: 22, color: AppColors.line),
                en,
              ],
            ),
        ],
      ),
    );
  }
}

class _LanguageBlock extends StatelessWidget {
  const _LanguageBlock({required this.languageCode, required this.label, required this.source});

  final String languageCode;
  final String label;
  final String source;

  @override
  Widget build(BuildContext context) => Column(
    key: Key('library-body-$languageCode'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.faint, letterSpacing: 0.3),
      ),
      const SizedBox(height: 4),
      TemplateBodyView(source: source, languageCode: languageCode),
    ],
  );
}

/// The label of a section type (`SectionType` in the back end); an unknown type is shown as it is.
String sectionTypeLabel(AppLocalizations l10n, String type) => switch (type) {
  'description' => l10n.librarySectionDescription,
  'objectives' => l10n.librarySectionObjectives,
  'benefits' => l10n.librarySectionBenefits,
  'risks' => l10n.librarySectionRisks,
  'alternatives' => l10n.librarySectionAlternatives,
  'refusal_consequences' => l10n.librarySectionRefusal,
  'post_care' => l10n.librarySectionPostCare,
  'local_anaesthesia' => l10n.librarySectionLocalAnaesthesia,
  'radiography' => l10n.librarySectionRadiography,
  'patient_questions' => l10n.librarySectionPatientQuestions,
  'patient_ack' => l10n.librarySectionPatientAck,
  'doctor_ack' => l10n.librarySectionDoctorAck,
  'guardian' => l10n.librarySectionGuardian,
  'general' => l10n.librarySectionGeneral,
  // A doctor's additions block in a customised consent (docs/dental-consent-api.md §10).
  'additions' => l10n.customSectionAdditions,
  _ => type.replaceAll('_', ' '),
};
