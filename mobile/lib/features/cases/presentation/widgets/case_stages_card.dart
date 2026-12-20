import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/utils/dates.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/case_models.dart';
import '../case_labels.dart';
import 'outcome_sheet.dart';

/// «مراحل القضية»: every stage of the case (each with its own documents, draft and review), «إضافة مرحلة» once the
/// latest is approved, and the final outcome.
class CaseStagesCard extends StatelessWidget {
  const CaseStagesCard({super.key, required this.dentalCase});
  final DentalCase dentalCase;

  @override
  Widget build(BuildContext context) {
    final c = dentalCase;
    final outcome = c.outcome;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons.layers, size: 18, color: AppColors.teal600),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('مراحل القضية', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              Text('${c.stages.length}', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
            ],
          ),
          const SizedBox(height: 4),
          for (final s in c.stages)
            ListTile(
              key: Key('stage-${s.no}'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              selected: s.id == c.id,
              leading: CircleAvatar(
                radius: 13,
                backgroundColor: s.id == c.id ? AppColors.teal600 : AppColors.teal50,
                child: Text('${s.no}', style: TextStyle(fontSize: 12, color: s.id == c.id ? Colors.white : AppColors.teal700)),
              ),
              title: Text(stageName(s.stage), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${ltr(s.code)} · ${AppDates.both(s.receivedOn)}', style: TextStyle(fontSize: 12, color: AppColors.muted)),
              trailing: ToneBadge(s.status.label, tone: s.status.tone),
              onTap: s.id == c.id ? null : () => context.push('/cases/${s.id}'),
            ),
          if (c.canAddStage) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              key: const Key('add-stage'),
              onPressed: () => context.push('/cases/${c.id}/stages/new'),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: const Text('إضافة مرحلة'),
            ),
          ] else if (outcome == null && c.latestStage?.status != CaseStatus.approved)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('تُضاف المرحلة التالية بعد اعتماد المحامي للمرحلة الحالية.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ),
          const Divider(height: 24),
          if (outcome != null)
            Row(
              children: [
                const Text('النتيجة النهائية: ', style: TextStyle(fontWeight: FontWeight.w600)),
                Flexible(
                  child: ToneBadge(outcome.outcome.label, tone: outcome.outcome.tone, icon: LucideIcons.flag),
                ),
                const Spacer(),
                TextButton(key: const Key('edit-outcome'), onPressed: () => showOutcomeSheet(context, c), child: const Text('تعديل')),
              ],
            )
          else if (c.canRecordOutcome)
            TextButton.icon(
              key: const Key('record-outcome'),
              onPressed: () => showOutcomeSheet(context, c),
              icon: const Icon(LucideIcons.flag, size: 18),
              label: const Text('تسجيل النتيجة النهائية للقضية'),
            )
          else
            Text('تُسجَّل النتيجة النهائية بعد اعتماد أول رد.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
          if (outcome?.note case final note? when note.isNotEmpty) Text(note, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
        ],
      ),
    );
  }
}
