import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/case_models.dart';
import '../../domain/case_stages.dart';
import '../case_labels.dart';

/// A round marker on the journey map: an icon, never a number.
class StageDot extends StatelessWidget {
  const StageDot({super.key, this.icon, this.color, this.filled = false, this.size = 26});
  final IconData? icon;
  final Color? color;
  final bool filled;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.ink2;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? c : AppColors.bg2,
        border: filled ? null : Border.all(color: color == null ? AppColors.bg2 : c, width: 1.5),
      ),
      child: Icon(icon ?? LucideIcons.check, size: size * .5, color: filled ? (AppColors.isDark ? AppColors.bg : Colors.white) : c),
    );
  }
}

enum _Node { done, skipped, current, waiting, next, outcome }

/// «خريطة المسار»: the case's stages as a line of markers — done (check), skipped (a settlement that didn't happen),
/// the current one (its group's icon), then what comes next or the outcome. Under each run of the same kind of stage,
/// its short name.
class JourneyStepper extends StatelessWidget {
  const JourneyStepper({super.key, required this.stages, this.outcome});
  final List<StageSummary> stages;
  final OutcomeRecord? outcome;

  _Node _state(int i) {
    final s = stages[i];
    final latest = i == stages.length - 1;
    if (s.stage == CaseStage.settlement) {
      if (!latest) return _Node.skipped;
      return outcome?.outcome == CaseOutcome.settled ? _Node.done : _Node.current;
    }
    if (s.status == CaseStatus.approved && (!latest || outcome != null)) return _Node.done;
    return latest ? _Node.current : _Node.waiting;
  }

  @override
  Widget build(BuildContext context) {
    final nodes = <(_Node, StageGroup?, String?)>[];
    String? previous;
    for (var i = 0; i < stages.length; i++) {
      final label = stages[i].stage?.shortLabel ?? 'الرد';
      final state = _state(i);
      nodes.add((state, stages[i].stage?.group, label != previous || state == _Node.current ? label : null));
      previous = label;
    }
    final o = outcome;
    if (o != null) {
      nodes.add((_Node.outcome, null, o.outcome.label));
    } else {
      nodes.add((_Node.next, null, null));
    }

    Widget marker((_Node, StageGroup?, String?) n, double k) {
      final (state, group, _) = n;
      final color = group?.tone.colors.$2 ?? AppColors.teal600;
      return switch (state) {
        _Node.done => StageDot(color: color, filled: true, size: 26 * k),
        _Node.skipped => StageDot(icon: LucideIcons.minus, color: AppColors.faint, size: 26 * k),
        _Node.current => Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: group?.tone.colors.$1 ?? AppColors.teal50, width: 4),
          ),
          child: StageDot(icon: group?.icon, color: color, filled: true, size: 30 * k),
        ),
        _Node.waiting => StageDot(icon: group?.icon, color: color, size: 26 * k),
        _Node.outcome => StageDot(icon: LucideIcons.flag, color: o!.outcome.tone.colors.$2, filled: true, size: 26 * k),
        _Node.next => Container(
          width: 26 * k,
          height: 26 * k,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.line2, width: 1.5),
          ),
        ),
      };
    }

    return LayoutBuilder(
      builder: (context, box) {
        // Up to ten stages: the markers shrink to fit rather than scroll.
        final slot = (box.maxWidth / (nodes.length * 1.35)).clamp(22.0, 38.0);
        final k = slot / 38;
        final children = <Widget>[];
        for (var i = 0; i < nodes.length; i++) {
          final label = nodes[i].$3;
          children.add(
            SizedBox(
              width: slot,
              child: Column(
                children: [
                  SizedBox(
                    height: slot,
                    child: Center(child: marker(nodes[i], k)),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 16,
                    child: OverflowBox(
                      maxWidth: 76,
                      child: label == null
                          ? const SizedBox.shrink()
                          : Text(
                              label,
                              maxLines: 1,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                color: nodes[i].$1 == _Node.current ? AppColors.ink : AppColors.muted,
                                fontWeight: nodes[i].$1 == _Node.current ? FontWeight.w700 : FontWeight.w400,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
          if (i < nodes.length - 1) {
            final reached = nodes[i + 1].$1 != _Node.next;
            children.add(
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: slot / 2 - 1),
                  child: Container(height: 2, color: reached ? AppColors.teal500 : AppColors.line2),
                ),
              ),
            );
          }
        }
        return Row(key: const Key('journey'), crossAxisAlignment: CrossAxisAlignment.start, children: children);
      },
    );
  }
}

/// A tinted note: «ما الذي قد يأتي بعدها؟», guidance, warnings.
class StageNote extends StatelessWidget {
  const StageNote(this.text, {super.key, this.tone = Tone.blue, this.icon = LucideIcons.info});
  final String text;
  final Tone tone;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = tone.colors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 12.5, color: fg, height: 1.5)),
          ),
        ],
      ),
    );
  }
}
