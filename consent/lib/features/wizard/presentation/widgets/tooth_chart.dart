import 'dart:math';

import 'package:dl_core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';

enum Dentition { permanent, primary }

/// An FDI odontogram as the doctor faces the patient: the patient's right (quadrants 1 and 4, or 5 and 8) on the
/// left of the screen, whatever the app's language. Upper row 18…11 | 21…28, lower row 48…41 | 31…38; the primary
/// teeth 55…51 | 61…65 and 85…81 | 71…75. Each tooth toggles with a tap.
class ToothChart extends StatelessWidget {
  const ToothChart({super.key, required this.dentition, required this.selected, required this.onToggle});

  final Dentition dentition;
  final Set<int> selected;
  final ValueChanged<int> onToggle;

  static const _midline = 14.0;
  static const _gap = 2.0;
  static const _jawGap = 8.0;

  /// Quadrant [q]'s teeth as drawn, left to right: from the back on the patient's right side, from the midline on the left.
  static List<int> row(int q) {
    final count = q <= 4 ? 8 : 5;
    final teeth = [for (var i = 1; i <= count; i++) q * 10 + i];
    return const {1, 4, 5, 8}.contains(q) ? teeth.reversed.toList() : teeth;
  }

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
          final height = min(52.0, max(34.0, width * 1.9));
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
              _Labels(left: l10n.toothChartUpperRight, right: l10n.toothChartUpperLeft, textDirection: textDirection),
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
              _Labels(left: l10n.toothChartLowerRight, right: l10n.toothChartLowerLeft, textDirection: textDirection),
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
    // The root end rounder than the crown: upper teeth root up, lower teeth root down.
    final root = Radius.circular(width / 2);
    const crown = Radius.circular(5);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: upper ? root : crown, bottom: upper ? crown : root),
      side: BorderSide(color: selected ? BrandColors.primary : AppColors.line2),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: AppLocalizations.of(context).toothChartTooth(number),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: ToothChart._gap / 2),
        child: Material(
          color: selected ? BrandColors.primary : AppColors.surface,
          shape: shape,
          child: InkWell(
            key: Key('tooth-$number'),
            customBorder: shape,
            onTap: onTap,
            child: SizedBox(
              width: width,
              height: height,
              child: Padding(
                padding: const EdgeInsets.all(1.5),
                child: FittedBox(
                  child: Text(
                    '$number',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: selected ? BrandColors.onPrimary : AppColors.ink2),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A quadrant label on each side, with the R and L markers of the patient's sides at the edges.
class _Labels extends StatelessWidget {
  const _Labels({required this.left, required this.right, required this.textDirection});

  final String left;
  final String right;
  final TextDirection textDirection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted);
    Widget label(String text, TextAlign align) => Expanded(
      child: Text(text, textDirection: textDirection, textAlign: align, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
    );
    return Row(
      children: [
        _Side(mark: 'R', tooltip: l10n.toothChartPatientRight),
        const SizedBox(width: 6),
        label(left, TextAlign.left),
        label(right, TextAlign.right),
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
