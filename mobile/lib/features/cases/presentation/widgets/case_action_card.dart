import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/dates.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/case_models.dart';
import '../cases_providers.dart';
import 'start_analysis_button.dart';

/// The action card of a case's latest stage: on a case with several stages, what to do is about the newest one.
class LatestStageActionCard extends ConsumerWidget {
  const LatestStageActionCard({super.key, required this.dentalCase});
  final DentalCase dentalCase;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final latestId = dentalCase.latestStage?.id;
    if (latestId == null || latestId == dentalCase.id) return CaseActionCard(dentalCase: dentalCase);
    final latest = ref.watch(caseDetailProvider(latestId)).value;
    return latest == null ? const SizedBox.shrink() : CaseActionCard(dentalCase: latest);
  }
}

/// The "what to do now" card that changes with the case status (prototype caseActionCard).
class CaseActionCard extends StatelessWidget {
  const CaseActionCard({super.key, required this.dentalCase});
  final DentalCase dentalCase;

  @override
  Widget build(BuildContext context) {
    final c = dentalCase;
    final base = '/cases/${c.id}';
    return switch (c.status) {
      // Saved with its files, but the analysis never started (the start request failed, or the app closed).
      CaseStatus.draft => AppCard(
        color: AppColors.amber50,
        borderColor: AppColors.amberLine,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Row(
              icon: LucideIcons.circlePause,
              color: AppColors.amber600,
              title: 'لم يبدأ التحليل بعد',
              subtitle: 'القضية ومستنداتها محفوظة. ابدأ التحليل لإعداد مسودة الرد.',
              chevron: false,
            ),
            const SizedBox(height: 10),
            StartAnalysisButton(caseId: c.id, label: 'بدء التحليل'),
          ],
        ),
      ),
      CaseStatus.analyzing => AppCard(
        color: AppColors.teal50,
        borderColor: AppColors.teal100,
        onTap: () => context.push('$base/processing'),
        child: _Row(icon: LucideIcons.refreshCw, color: AppColors.teal600, title: 'التحليل الذكي جارٍ', subtitle: 'اضغط لمتابعة خطوات المعالجة'),
      ),
      CaseStatus.aiReady => AppCard(
        color: AppColors.violet50,
        borderColor: AppColors.violetLine,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Row(
              icon: LucideIcons.sparkles,
              color: AppColors.violet600,
              title: 'مسودة الرد جاهزة',
              subtitle: 'راجع التحليل والمسودة ثم أرسلها للمراجعة القانونية',
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: () => context.push('$base/analysis'), child: Text('التحليل (${c.positionStrength ?? 0}%)')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(onPressed: () => context.push('$base/draft'), child: const Text('مسودة الرد')),
                ),
              ],
            ),
          ],
        ),
      ),
      CaseStatus.lawyerReview => AppCard(
        color: AppColors.blue50,
        borderColor: AppColors.blueLine,
        onTap: () => context.push('$base/draft'),
        child: _Row(
          icon: LucideIcons.scale,
          color: AppColors.blue600,
          title: 'لدى المحامي للمراجعة',
          subtitle: 'أُرسلت ${c.submittedAt == null ? '' : AppDates.relative(c.submittedAt!)} · سنُشعرك فور الاعتماد',
        ),
      ),
      CaseStatus.approved => AppCard(
        color: AppColors.gold100,
        borderColor: AppColors.gold500,
        onTap: () => context.push('$base/approved'),
        child: _Row(
          icon: LucideIcons.stamp,
          color: AppColors.gold600,
          title: 'تم اعتماد الرد قانونيًا',
          subtitle: 'اعتمده ${c.lawyerName ?? 'المحامي'} — اضغط لعرض الرد المعتمد',
        ),
      ),
      CaseStatus.failed => AppCard(
        color: AppColors.red50,
        borderColor: AppColors.redLine,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Row(
              icon: LucideIcons.triangleAlert,
              color: AppColors.red600,
              title: 'تعذّر إنشاء التحليل',
              subtitle: 'أعد المحاولة؛ المستندات التي عولجت لا تُعالَج مرة أخرى.',
              chevron: false,
            ),
            const SizedBox(height: 10),
            StartAnalysisButton(caseId: c.id, label: 'إعادة التحليل'),
          ],
        ),
      ),
    };
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.color, required this.title, required this.subtitle, this.chevron = true});
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  /// Only on cards that open a page when tapped.
  final bool chevron;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: color, size: 24),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(subtitle, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
          ],
        ),
      ),
      if (chevron) Icon(LucideIcons.chevronLeft, size: 18, color: AppColors.muted),
    ],
  );
}
