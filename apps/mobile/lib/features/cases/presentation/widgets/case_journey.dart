import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/dates.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/section_title.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/case_models.dart';
import '../../domain/case_stages.dart';
import '../case_actions.dart';
import '../case_labels.dart';
import 'journey_stepper.dart';
import 'outcome_sheet.dart';

/// The date to watch on a stage (a hearing, an investigation, a session) and how far it is.
(String label, DateTime day, String distance)? stageKeyDate(DentalCase c) {
  final field = c.stage?.keyDateField;
  final day = field == null ? null : DateTime.tryParse(c.stageData[field] ?? '');
  if (field == null || day == null) return null;
  final label = c.stage!.fields.firstWhere((f) => f.key == field).label;
  final today = DateUtils.dateOnly(DateTime.now());
  final days = DateUtils.dateOnly(day).difference(today).inDays;
  final distance = switch (days) {
    0 => 'اليوم',
    1 => 'غدًا',
    > 1 => 'بعد $days يومًا',
    _ => 'منذ ${-days} يومًا',
  };
  return (label, day, distance);
}

/// «المرحلة الحالية»: the stage this page shows, with its status and the date to watch.
class CurrentStageCard extends StatelessWidget {
  const CurrentStageCard({super.key, required this.dentalCase});
  final DentalCase dentalCase;

  @override
  Widget build(BuildContext context) {
    final c = dentalCase;
    final stage = c.stage;
    final group = stage?.group;
    final latest = c.latestStage?.id == c.id;
    final keyDate = stageKeyDate(c);
    final soon = keyDate != null && !keyDate.$2.isBefore(DateUtils.dateOnly(DateTime.now()));
    return AppCard(
      borderColor: group?.tone.colors.$2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            children: [
              ToneBadge(
                latest ? 'المرحلة الحالية' : 'مرحلة سابقة',
                tone: latest ? (group?.tone ?? Tone.teal) : Tone.gray,
                icon: group?.icon ?? LucideIcons.fileText,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(stageName(stage), style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الحالة', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    Text(c.guidanceOnly ? 'توجيهات فقط' : c.status.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              if (keyDate != null)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(keyDate.$1, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                      Text(
                        '${AppDates.gregorian(keyDate.$2)} · ${keyDate.$3}',
                        style: TextStyle(fontWeight: FontWeight.w700, color: soon && latest ? AppColors.red600 : AppColors.ink),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// «السجل»: every stage of the case, then adding the next one and the final outcome.
class StageHistory extends StatelessWidget {
  const StageHistory({super.key, required this.dentalCase});
  final DentalCase dentalCase;

  @override
  Widget build(BuildContext context) {
    final c = dentalCase;
    final outcome = c.outcome;
    final latestIsOpen = outcome == null && c.latestStage?.id == c.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (latestIsOpen && c.stage != null) ...[
          const SizedBox(height: 10),
          StageNote('ما الذي قد يأتي بعدها؟ ${c.stage!.group.whatsNext}', icon: LucideIcons.signpost),
        ],
        const SectionTitle('السجل', icon: LucideIcons.history),
        for (final s in c.stages.reversed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              key: Key('history-${s.id}'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              borderColor: s.id == c.id ? AppColors.teal500 : null,
              onTap: s.id == c.id ? null : () => context.push('/cases/${s.id}'),
              child: Row(
                children: [
                  StageDot(icon: s.stage?.group.icon, color: s.stage?.group.tone.colors.$2, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(stageName(s.stage), style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(AppDates.both(s.receivedOn), style: TextStyle(fontSize: 12, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  _historyBadge(c, s),
                ],
              ),
            ),
          ),
        if (c.canAddStage)
          OutlinedButton.icon(
            key: const Key('add-stage'),
            onPressed: () => context.push('/cases/${c.id}/stages/new'),
            icon: const Icon(LucideIcons.plus, size: 18),
            label: const Text('إضافة مرحلة'),
          )
        else if (outcome == null && c.latestStage?.status != CaseStatus.approved)
          Text('تُضاف المرحلة التالية بعد اعتماد المحامي للمرحلة الحالية.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
        const SizedBox(height: 8),
        if (outcome != null)
          AppCard(
            child: Row(
              children: [
                StageDot(icon: LucideIcons.flag, color: outcome.outcome.tone.colors.$2, filled: true),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('انتهت القضية: ${outcome.outcome.label}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      if (outcome.note case final note? when note.isNotEmpty) Text(note, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    ],
                  ),
                ),
                TextButton(key: const Key('edit-outcome'), onPressed: () => showOutcomeSheet(context, c), child: const Text('تعديل')),
              ],
            ),
          )
        else if (c.canRecordOutcome)
          TextButton.icon(
            key: const Key('record-outcome'),
            onPressed: () => showOutcomeSheet(context, c),
            icon: const Icon(LucideIcons.flag, size: 18),
            label: const Text('بماذا انتهت القضية؟'),
          ),
      ],
    );
  }

  static Widget _historyBadge(DentalCase c, StageSummary s) {
    final latest = c.latestStage?.id == s.id;
    if (s.stage == CaseStage.settlement) {
      if (c.outcome?.outcome == CaseOutcome.settled && latest) return const ToneBadge('تمت التسوية', tone: Tone.green);
      return latest ? const ToneBadge('جلسة الصلح', tone: Tone.gold) : const ToneBadge('لم تتم', tone: Tone.gray);
    }
    if (s.status == CaseStatus.approved) return ToneBadge('معتمدة ${AppDates.gregorian(s.approvedAt ?? s.receivedOn)}', tone: Tone.green);
    return ToneBadge(s.status.label, tone: s.status.tone);
  }
}

/// «التسوية والصلح»: guidance before and during the session, then how it ended — settled closes the case, otherwise
/// the case moves on to court. No data, documents, analysis or credits.
class SettlementGuidance extends ConsumerStatefulWidget {
  const SettlementGuidance({super.key, required this.dentalCase});
  final DentalCase dentalCase;

  // General guidance until the client's lawyer approves the final wording.
  static const tips = <(String, String)>[
    ('قبل الجلسة', 'راجع ملف المريض ومستنداتك، وحدّد مسبقًا ما يمكنك قبوله وما لا يمكنك قبوله.'),
    ('لا إقرار بالخطأ', 'الصلح ليس اعترافًا. تجنّب أي عبارة تُفهم إقرارًا بخطأ طبي، واطلب أن يُذكر في الاتفاق أنه «دون إقرار بالمسؤولية».'),
    ('الهدوء والمهنية', 'استمع لطلبات المريض دون مقاطعة، ولا تدخل في جدال حول المسؤولية أثناء الجلسة.'),
    ('وثّق الاتفاق', 'اطلب محضر صلح مكتوبًا وموقّعًا يذكر المبلغ إن وُجد، وتنازل المريض عن الشكوى والمطالبة، واحتفظ بنسخة منه.'),
    ('قبل التوقيع', 'لا توقّع على مبلغ أو تعهّد قبل أن تعرضه على المحامي.'),
  ];

  @override
  ConsumerState<SettlementGuidance> createState() => _SettlementGuidanceState();
}

class _SettlementGuidanceState extends ConsumerState<SettlementGuidance> {
  bool _saving = false;

  Future<void> _settled() async {
    setState(() => _saving = true);
    try {
      await ref.read(caseActionsProvider.notifier).recordOutcome(widget.dentalCase, CaseOutcome.settled);
    } on Object catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.dentalCase;
    final open = c.outcome == null && c.latestStage?.id == c.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.gold100, borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(LucideIcons.handshake, color: AppColors.gold600),
              const SizedBox(height: 6),
              Text(
                'لا تحتاج هذه المرحلة بيانات',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.goldInk),
              ),
              Text('توجيهات تساعدك قبل جلسة الصلح وأثناءها، دون خصم من رصيدك.', style: TextStyle(fontSize: 12.5, color: AppColors.goldInk2)),
            ],
          ),
        ),
        const SectionTitle('التوجيهات', icon: LucideIcons.listChecks),
        for (final (title, text) in SettlementGuidance.tips)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StageDot(icon: LucideIcons.lightbulb, color: AppColors.gold600),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(text, style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (open) ...[
          const SizedBox(height: 8),
          const Text('بماذا انتهت جلسة الصلح؟', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('settled'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.isDark ? const Color(0xFF15803D) : AppColors.green600, foregroundColor: Colors.white),
            onPressed: _saving || !c.canRecordOutcome ? null : _settled,
            icon: const Icon(LucideIcons.check),
            label: const Text('تمت التسوية · إغلاق القضية'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('not-settled'),
            onPressed: _saving || !c.canAddStage ? null : () => context.push('/cases/${c.id}/stages/new?stage=${CaseStage.courtMemo.name}'),
            child: const Text('لم تتم · الانتقال إلى القضاء'),
          ),
        ],
      ],
    );
  }
}
