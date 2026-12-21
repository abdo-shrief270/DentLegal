import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/case_models.dart';
import '../../domain/case_stages.dart';
import '../case_labels.dart';

/// A selectable row in the wizard's style (teal tint, border and check when selected).
class ChoiceRow extends StatelessWidget {
  const ChoiceRow({super.key, required this.title, this.hint, this.leading, this.trailing, this.selected = false, this.onTap});
  final String title;
  final String? hint;
  final Widget? leading;
  final Widget? trailing;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      borderColor: selected ? AppColors.teal500 : null,
      color: selected ? AppColors.teal50 : null,
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                if (hint != null) Text(hint!, style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
          ?trailing,
          if (selected) Icon(LucideIcons.circleCheck, color: AppColors.teal600),
        ],
      ),
    ),
  );
}

/// «ما نوع المرحلة التي أنت فيها؟»: the four groups as cards; tapping one opens its stages ([showStagePicker]).
class StageGroupCards extends StatelessWidget {
  const StageGroupCards({super.key, required this.selected, required this.onPick, this.suggested = const []});

  /// The stage picked so far: its group's card is highlighted.
  final CaseStage? selected;
  final ValueChanged<CaseStage> onPick;

  /// Where the case usually goes next (adding a stage): listed first in the sheet.
  final List<CaseStage> suggested;

  @override
  Widget build(BuildContext context) {
    Widget card(StageGroup g) {
      final on = selected?.group == g;
      final (bg, fg) = g.tone.colors;
      return AppCard(
        key: Key('group-${g.name}'),
        borderColor: on ? AppColors.teal500 : null,
        color: on ? AppColors.teal50 : null,
        onTap: () async {
          final stage = g.stages.length == 1
              ? g.stages.single
              : await showStagePicker(context, g, selected: selected?.group == g ? selected : null, suggested: suggested);
          if (stage != null) onPick(stage);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(13)),
                  child: Icon(g.icon, color: fg),
                ),
                const Spacer(),
                if (on) Icon(LucideIcons.circleCheck, color: AppColors.teal600),
              ],
            ),
            const SizedBox(height: 10),
            Text(g.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            Text(g.hint, style: TextStyle(fontSize: 12, color: AppColors.muted)),
          ],
        ),
      );
    }

    return Column(
      children: [
        for (final row in const [
          [StageGroup.statement, StageGroup.settlement],
          [StageGroup.court, StageGroup.insurance],
        ]) ...[
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: card(row[0])),
                const SizedBox(width: 10),
                Expanded(child: card(row[1])),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

/// The group's stages in a bottom sheet («القضاء والاعتراض: أي خطوة بالتحديد؟»); returns the one picked.
Future<CaseStage?> showStagePicker(BuildContext context, StageGroup group, {CaseStage? selected, List<CaseStage> suggested = const []}) =>
    showModalBottomSheet<CaseStage>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _StageSheet(group: group, selected: selected, suggested: suggested),
    );

class _StageSheet extends StatefulWidget {
  const _StageSheet({required this.group, this.selected, this.suggested = const []});
  final StageGroup group;
  final CaseStage? selected;
  final List<CaseStage> suggested;

  @override
  State<_StageSheet> createState() => _StageSheetState();
}

class _StageSheetState extends State<_StageSheet> {
  late CaseStage? _stage = widget.selected;

  @override
  Widget build(BuildContext context) {
    final stages = [...widget.group.stages.where(widget.suggested.contains), ...widget.group.stages.where((s) => !widget.suggested.contains(s))];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${widget.group.label}: أي خطوة بالتحديد؟', style: Theme.of(context).textTheme.titleMedium),
            Text(widget.group.ends, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
            const SizedBox(height: 10),
            for (final s in stages)
              ChoiceRow(
                key: Key('stage-${s.name}'),
                title: s.label,
                hint: s.hint,
                selected: _stage == s,
                trailing: widget.suggested.contains(s)
                    ? const Padding(
                        padding: EdgeInsetsDirectional.only(end: 6),
                        child: ToneBadge('المعتاد', tone: Tone.teal),
                      )
                    : null,
                onTap: () => setState(() => _stage = s),
              ),
            FilledButton(key: const Key('pick-stage'), onPressed: _stage == null ? null : () => Navigator.pop(context, _stage), child: const Text('متابعة')),
          ],
        ),
      ),
    );
  }
}
