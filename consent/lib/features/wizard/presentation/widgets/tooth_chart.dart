import 'dart:math';

import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import 'tooth_glyph.dart';

enum Dentition { permanent, primary }

/// An FDI odontogram as the doctor faces the patient: the patient's right (quadrants 1 and 4, or 5 and 8) on the
/// left of the screen, whatever the app's language. Upper row 18…11 | 21…28, lower row 48…41 | 31…38; the primary
/// teeth 55…51 | 61…65 and 85…81 | 71…75. Each tooth toggles with a tap.
class ToothChart extends StatelessWidget {
  const ToothChart({super.key, required this.dentition, required this.selected, required this.onToggle, this.onToggleQuadrant});

  final Dentition dentition;
  final Set<int> selected;
  final ValueChanged<int> onToggle;

  /// Tapping a quadrant's name marks all its teeth, or clears them when all are already marked.
  final ValueChanged<List<int>>? onToggleQuadrant;

  static const _midline = 14.0;
  static const _gap = 2.0;
  static const _jawGap = 8.0;

  /// Quadrant [q]'s teeth as drawn, left to right: from the back on the patient's right side, from the midline on the left.
  static List<int> row(int q) {
    final count = q <= 4 ? 8 : 5;
    final teeth = [for (var i = 1; i <= count; i++) q * 10 + i];
    return const {1, 4, 5, 8}.contains(q) ? teeth.reversed.toList() : teeth;
  }

  VoidCallback? _quadrant(int q) => onToggleQuadrant == null ? null : () => onToggleQuadrant!(row(q));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textDirection = Directionality.of(context);
    final (ur, ul, lr, ll) = dentition == Dentition.permanent ? (1, 2, 4, 3) : (5, 6, 8, 7);
    final perHalf = row(ur).length;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, c) {
          final available = c.maxWidth.isFinite ? c.maxWidth : 360.0;
          final width = max(10.0, min(34.0, (available - _midline) / (2 * perHalf) - _gap));
          final height = min(78.0, max(38.0, width * 2.35));
          Widget teeth(int q, {required bool upper}) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final n in row(q)) _Tooth(number: n, upper: upper, width: width, height: height, selected: selected.contains(n), onTap: () => onToggle(n)),
            ],
          );
          Widget half(int upperQ, int lowerQ) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              teeth(upperQ, upper: true),
              const SizedBox(height: _jawGap),
              teeth(lowerQ, upper: false),
            ],
          );
          return Column(
            key: const Key('tooth-chart'),
            mainAxisSize: MainAxisSize.min,
            children: [
              _Labels(
                left: l10n.toothChartUpperRight,
                right: l10n.toothChartUpperLeft,
                textDirection: textDirection,
                onLeft: _quadrant(ur),
                onRight: _quadrant(ul),
              ),
              const SizedBox(height: 6),
              CustomPaint(
                painter: _Midline(dashed: AppColors.faint, plane: AppColors.line2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    half(ur, lr),
                    const SizedBox(width: _midline),
                    half(ul, ll),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              _Labels(
                left: l10n.toothChartLowerRight,
                right: l10n.toothChartLowerLeft,
                textDirection: textDirection,
                onLeft: _quadrant(lr),
                onRight: _quadrant(ll),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Tooth extends StatelessWidget {
  const _Tooth({required this.number, required this.upper, required this.width, required this.height, required this.selected, required this.onTap});

  final int number;
  final bool upper;
  final double width;
  final double height;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final chipHeight = max(13.0, width * 0.72);
    final glyph = SizedBox(
      width: width,
      height: height - chipHeight - 3,
      child: CustomPaint(
        painter: ToothGlyphPainter(
          kind: ToothKind.of(number),
          upper: upper,
          fill: selected ? BrandColors.primary : AppColors.surface,
          stroke: selected ? BrandColors.primary : AppColors.muted,
          neck: selected ? BrandColors.onPrimary.withValues(alpha: 0.55) : AppColors.line2,
        ),
      ),
    );
    final chip = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: width,
      height: chipHeight,
      decoration: BoxDecoration(color: selected ? BrandColors.primary : BrandColors.soft, borderRadius: BorderRadius.circular(chipHeight / 2)),
      padding: const EdgeInsets.symmetric(horizontal: 1.5, vertical: 1),
      child: FittedBox(
        child: Text(
          '$number',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: selected ? BrandColors.onPrimary : BrandColors.primary),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: AppLocalizations.of(context).toothChartTooth(number),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: ToothChart._gap / 2),
        child: InkWell(
          key: Key('tooth-$number'),
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: AnimatedScale(
            scale: selected ? 1.08 : 1,
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutBack,
            child: SizedBox(
              width: width,
              height: height,
              child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: upper ? [chip, glyph] : [glyph, chip]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A quadrant label on each side, with the R and L markers of the patient's sides at the edges.
class _Labels extends StatelessWidget {
  const _Labels({required this.left, required this.right, required this.textDirection, this.onLeft, this.onRight});

  final String left;
  final String right;
  final TextDirection textDirection;
  final VoidCallback? onLeft;
  final VoidCallback? onRight;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted);
    Widget label(String text, TextAlign align, VoidCallback? onTap) => Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Text(text, textDirection: textDirection, textAlign: align, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
        ),
      ),
    );
    return Row(
      children: [
        _Side(mark: 'R', tooltip: l10n.toothChartPatientRight),
        const SizedBox(width: 6),
        label(left, TextAlign.left, onLeft),
        label(right, TextAlign.right, onRight),
        const SizedBox(width: 6),
        _Side(mark: 'L', tooltip: l10n.toothChartPatientLeft),
      ],
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.mark, required this.tooltip});

  final String mark;
  final String tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: CircleAvatar(
      radius: 11,
      backgroundColor: BrandColors.soft,
      child: Text(
        mark,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: BrandColors.primary),
      ),
    ),
  );
}

/// The dashed midline between the patient's right and left, and the occlusal plane between the jaws.
class _Midline extends CustomPainter {
  _Midline({required this.dashed, required this.plane});

  final Color dashed;
  final Color plane;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    canvas.drawLine(
      Offset(0, y),
      Offset(size.width, y),
      Paint()
        ..color = plane
        ..strokeWidth = 1,
    );
    final x = size.width / 2;
    final dash = Paint()
      ..color = dashed
      ..strokeWidth = 1.4;
    for (var top = 0.0; top < size.height; top += 7) {
      canvas.drawLine(Offset(x, top), Offset(x, min(top + 4, size.height)), dash);
    }
  }

  @override
  bool shouldRepaint(_Midline old) => old.dashed != dashed || old.plane != plane;
}
