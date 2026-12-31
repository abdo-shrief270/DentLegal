import 'package:dl_core/theme/app_colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/wizard_state.dart';
import 'tooth_chart.dart';

/// The tooth chart in a bottom sheet, opened with the teeth in [initial] marked. Returns the marked teeth in FDI
/// order with «Done», or null when the sheet is dismissed.
Future<List<int>?> showToothChartSheet(BuildContext context, {required Set<int> initial}) => showModalBottomSheet<List<int>>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => ToothChartSheet(initial: initial),
);

class ToothChartSheet extends StatefulWidget {
  const ToothChartSheet({super.key, required this.initial});

  final Set<int> initial;

  @override
  State<ToothChartSheet> createState() => _ToothChartSheetState();
}

class _ToothChartSheetState extends State<ToothChartSheet> {
  late final Set<int> _selected = {...widget.initial};

  /// Opens on the primary teeth when only primary teeth are marked.
  late Dentition _dentition = _selected.isNotEmpty && _selected.every((n) => n >= 50) ? Dentition.primary : Dentition.permanent;

  void _toggle(int n) => setState(() => _selected.contains(n) ? _selected.remove(n) : _selected.add(n));

  void _toggleQuadrant(List<int> teeth) => setState(() => _selected.containsAll(teeth) ? _selected.removeAll(teeth) : _selected.addAll(teeth));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final permanentCount = _selected.where((n) => n < 50).length;
    final primaryCount = _selected.length - permanentCount;
    String segment(String label, int count) => count == 0 ? label : '$label ($count)';
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        child: Column(
          key: const Key('tooth-chart-sheet'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: BrandColors.soft,
                  child: Icon(LucideIcons.grid3x3, size: 18, color: BrandColors.primary),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(l10n.toothChartTitle, style: Theme.of(context).textTheme.titleLarge)),
              ],
            ),
            const SizedBox(height: 6),
            Text(l10n.toothChartIntro, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
            const SizedBox(height: 12),
            SegmentedButton<Dentition>(
              key: const Key('tooth-chart-dentition'),
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: Dentition.permanent,
                  label: Text(
                    segment(l10n.toothChartPermanent, permanentCount),
                    key: const Key('tooth-chart-permanent'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment(
                  value: Dentition.primary,
                  label: Text(
                    segment(l10n.toothChartPrimary, primaryCount),
                    key: const Key('tooth-chart-primary'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              selected: {_dentition},
              onSelectionChanged: (v) => setState(() => _dentition = v.first),
            ),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.line),
              ),
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
              child: ToothChart(dentition: _dentition, selected: _selected, onToggle: _toggle, onToggleQuadrant: _toggleQuadrant),
            ),
            const SizedBox(height: 10),
            Text(
              _selected.isEmpty ? l10n.toothChartNone : l10n.toothChartSelected(_selected.length, ToothNumbers.format(_selected)),
              key: const Key('tooth-chart-summary'),
              style: TextStyle(fontSize: 12.5, color: _selected.isEmpty ? AppColors.faint : AppColors.ink2, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('tooth-chart-clear'),
                    onPressed: _selected.isEmpty ? null : () => setState(_selected.clear),
                    icon: const Icon(LucideIcons.eraser, size: 18),
                    label: Text(l10n.toothChartClear),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    key: const Key('tooth-chart-done'),
                    onPressed: () => Navigator.of(context).pop(ToothNumbers.sorted(_selected)),
                    icon: const Icon(LucideIcons.check, size: 18),
                    label: Text(l10n.toothChartDone),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
