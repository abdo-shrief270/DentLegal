import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/utils/dates.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/case_models.dart';
import '../../domain/case_stages.dart';
import '../case_labels.dart';
import 'journey_stepper.dart';

/// «قضيتي النشطة» on the home page: the journey map, then the current stage in its group's colour.
class ActiveCaseCard extends StatelessWidget {
  const ActiveCaseCard({super.key, required this.dentalCase, this.keyDate});
  final DentalCase dentalCase;

  /// The latest stage's date to watch, when known («الجلسة 5 يناير»).
  final (String, DateTime)? keyDate;

  @override
  Widget build(BuildContext context) {
    final c = dentalCase;
    final latest = c.latestStage;
    final group = latest?.stage?.group;
    final (bg, fg) = (group?.tone ?? Tone.teal).colors;
    final status = latest?.stage == CaseStage.settlement ? 'توجيهات جلسة الصلح' : c.currentStatus.label;
    return AppCard(
      key: const Key('active-case'),
      onTap: () => context.push('/cases/${latest?.id ?? c.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(ltr(c.code), style: TextStyle(fontSize: 12, color: AppColors.muted)),
              const Spacer(),
              if (group != null) ToneBadge('مسار ${group.label}', tone: group.tone, icon: LucideIcons.route),
            ],
          ),
          const SizedBox(height: 4),
          Text(c.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          if (c.stages.isNotEmpty) ...[const SizedBox(height: 14), JourneyStepper(stages: c.stages, outcome: c.outcome)],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                Icon(group?.icon ?? LucideIcons.fileText, color: fg),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stageName(latest?.stage),
                        style: TextStyle(fontWeight: FontWeight.w700, color: fg),
                      ),
                      Text(
                        [status, if (keyDate case (final label, final day)) '$label ${AppDates.gregorian(day)}'].join(' · '),
                        style: TextStyle(fontSize: 12.5, color: fg),
                      ),
                    ],
                  ),
                ),
                Icon(LucideIcons.chevronLeft, color: fg, size: 18),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
