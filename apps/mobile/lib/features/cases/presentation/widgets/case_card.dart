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

class CaseCard extends StatelessWidget {
  const CaseCard({super.key, required this.dentalCase});
  final DentalCase dentalCase;

  @override
  Widget build(BuildContext context) {
    final c = dentalCase;
    return AppCard(
      onTap: () => context.go('/cases/${c.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(ltr(c.code), style: TextStyle(fontSize: 12, color: AppColors.muted)),
              const Spacer(),
              ToneBadge(c.currentStatus.label, tone: c.currentStatus.tone, icon: c.currentStatus.icon),
            ],
          ),
          const SizedBox(height: 4),
          Text(c.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          if (c.outcome != null || c.stages.length > 1) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (c.stages.length > 1)
                  ToneBadge(
                    stageName(c.latestStage?.stage),
                    tone: c.latestStage?.stage?.group.tone ?? Tone.gray,
                    icon: c.latestStage?.stage?.group.icon ?? LucideIcons.layers,
                  ),
                if (c.outcome != null) ToneBadge(c.outcome!.outcome.label, tone: c.outcome!.outcome.tone, icon: LucideIcons.flag),
              ],
            ),
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(LucideIcons.landmark, size: 14, color: AppColors.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  c.authority,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Icon(LucideIcons.clock, size: 14, color: AppColors.muted),
              const SizedBox(width: 6),
              Text('آخر تحديث ${AppDates.relative(c.updatedAt)}', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
            ],
          ),
        ],
      ),
    );
  }
}
