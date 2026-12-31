import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../domain/box_geometry.dart';
import '../../domain/ocr_models.dart';

enum _Corner { topLeft, topRight, bottomLeft, bottomRight }

/// The crop screen's image: the photo turned [quarterTurns] clockwise, with a crop frame the user drags by its four
/// corner handles or moves as a whole. [crop] is normalised to the turned image; the editor is controlled (the parent
/// keeps [crop] and gets every change through [onCrop]).
///
/// A small widget of our own rather than a package: it needs nothing native (the same code on the web, Android and
/// iOS), stays inside the screen guard, keeps the image in memory, and the cropping itself is done with the `image`
/// package off the UI thread, on the exact rectangle shown here.
class SheetCropEditor extends StatelessWidget {
  const SheetCropEditor({
    super.key,
    required this.bytes,
    required this.imageSize,
    required this.quarterTurns,
    required this.crop,
    required this.onCrop,
    this.padding = 22,
  });

  final Uint8List bytes;

  /// The unturned image's pixel size (of the working copy; [bytes] may be a smaller preview of the same aspect).
  final Size imageSize;
  final int quarterTurns;
  final NormBox crop;
  final ValueChanged<NormBox> onCrop;

  /// Room around the image for the handles.
  final double padding;

  /// The smallest crop, as a share of each side.
  static const minShare = 0.12;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final area = Size(math.max(0, constraints.maxWidth - 2 * padding), math.max(0, constraints.maxHeight - 2 * padding));
        final dest = fittedRect(rotatedSize(imageSize, quarterTurns), area).shift(Offset(padding, padding));
        final frame = _toRect(crop, dest);

        void update(Rect r) => onCrop(widgetToBox(r, dest: dest));

        Widget handle(_Corner c) {
          final at = switch (c) {
            _Corner.topLeft => frame.topLeft,
            _Corner.topRight => frame.topRight,
            _Corner.bottomLeft => frame.bottomLeft,
            _Corner.bottomRight => frame.bottomRight,
          };
          return Positioned(
            left: at.dx - 22,
            top: at.dy - 22,
            width: 44,
            height: 44,
            child: GestureDetector(
              key: Key('ocr-crop-handle-${c.name}'),
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (d) => update(_dragCorner(frame, c, d.delta, dest)),
              child: Center(
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: Theme.of(context).colorScheme.primary, width: 3),
                    boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
                  ),
                ),
              ),
            ),
          );
        }

        return Stack(
          children: [
            Positioned.fromRect(
              rect: dest,
              child: RotatedBox(
                quarterTurns: normaliseTurns(quarterTurns),
                child: Image.memory(bytes, fit: BoxFit.fill, gaplessPlayback: true, filterQuality: FilterQuality.medium),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: _FramePainter(frame))),
            ),
            Positioned.fromRect(
              rect: frame.deflate(18),
              child: GestureDetector(
                key: const Key('ocr-crop-frame'),
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (d) => update(_move(frame, d.delta, dest)),
              ),
            ),
            for (final c in _Corner.values) handle(c),
          ],
        );
      },
    );
  }

  static Rect _toRect(NormBox b, Rect dest) => Rect.fromLTWH(dest.left + b.x * dest.width, dest.top + b.y * dest.height, b.w * dest.width, b.h * dest.height);

  static Rect _dragCorner(Rect r, _Corner c, Offset delta, Rect dest) {
    final minW = dest.width * minShare;
    final minH = dest.height * minShare;
    var (l, t, rr, b) = (r.left, r.top, r.right, r.bottom);
    switch (c) {
      case _Corner.topLeft:
        l = (l + delta.dx).clamp(dest.left, rr - minW);
        t = (t + delta.dy).clamp(dest.top, b - minH);
      case _Corner.topRight:
        rr = (rr + delta.dx).clamp(l + minW, dest.right);
        t = (t + delta.dy).clamp(dest.top, b - minH);
      case _Corner.bottomLeft:
        l = (l + delta.dx).clamp(dest.left, rr - minW);
        b = (b + delta.dy).clamp(t + minH, dest.bottom);
      case _Corner.bottomRight:
        rr = (rr + delta.dx).clamp(l + minW, dest.right);
        b = (b + delta.dy).clamp(t + minH, dest.bottom);
    }
    return Rect.fromLTRB(l, t, rr, b);
  }

  static Rect _move(Rect r, Offset delta, Rect dest) {
    final dx = delta.dx.clamp(dest.left - r.left, dest.right - r.right);
    final dy = delta.dy.clamp(dest.top - r.top, dest.bottom - r.bottom);
    return r.shift(Offset(dx, dy));
  }
}

/// Dims what is cut away; a white frame with thirds lines.
class _FramePainter extends CustomPainter {
  _FramePainter(this.frame);

  final Rect frame;

  @override
  void paint(Canvas canvas, Size size) {
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(frame);
    canvas.drawPath(outside, Paint()..color = Colors.black.withValues(alpha: 0.55));
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(frame, line);
    final thin = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    for (final f in [1 / 3, 2 / 3]) {
      canvas.drawLine(Offset(frame.left + frame.width * f, frame.top), Offset(frame.left + frame.width * f, frame.bottom), thin);
      canvas.drawLine(Offset(frame.left, frame.top + frame.height * f), Offset(frame.right, frame.top + frame.height * f), thin);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.frame != frame;
}
