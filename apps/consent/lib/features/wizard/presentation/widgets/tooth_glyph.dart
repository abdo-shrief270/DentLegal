import 'package:material_ui/material_ui.dart';

/// The outline drawn for a tooth on the chart, from its FDI number: incisors (1, 2), canines (3), premolars (4, 5 in
/// the permanent teeth) and molars (6–8, and 4–5 in the primary teeth).
enum ToothKind {
  incisor,
  canine,
  premolar,
  molar;

  static ToothKind of(int fdi) {
    final quadrant = fdi ~/ 10;
    final position = fdi % 10;
    if (position <= 2) return incisor;
    if (position == 3) return canine;
    if (quadrant >= 5) return molar;
    return position <= 5 ? premolar : molar;
  }
}

/// Simplified tooth outlines in a 24 × 36 box, root at the top and crown at the bottom (an upper tooth; a lower tooth
/// is the same outline flipped). The same coordinates are used by the consent PDF's chart (`ToothGlyph.php`), so the
/// app and the signed document draw the same shapes.
abstract final class ToothGlyph {
  static const width = 24.0;
  static const height = 36.0;

  /// The outline as cubic segments: a start point, then (control 1, control 2, end) triples.
  static const Map<ToothKind, List<double>> outlines = {
    ToothKind.molar: [
      3, 22, //
      2, 15, 3, 6, 5, 2, 6, 0, 8, 1, 8.5, 4, 9, 6.5, 9.5, 9, 10, 12, //
      10.5, 9, 11, 4, 12, 3, 13, 4, 13.5, 9, 14, 12, 14.5, 9, 15, 6.5, 15.5, 4, //
      16, 1, 18, 0, 19, 2, 21, 6, 22, 15, 21, 22, //
      22.5, 26, 22.5, 30, 21, 33, 19.5, 35.5, 17, 35, 15.5, 33.5, //
      14.5, 35, 13, 35.5, 12, 34, 11, 35.5, 9.5, 35, 8.5, 33.5, //
      7, 35, 4.5, 35.5, 3, 33, 1.5, 30, 1.5, 26, 3, 22,
    ],
    ToothKind.premolar: [
      5, 22, //
      4, 15, 6, 6, 9, 2, 10, 0.5, 11.5, 1.5, 12, 5, 12.5, 1.5, 14, 0.5, 15, 2, //
      18, 6, 20, 15, 19, 22, 20.5, 26, 20.5, 30, 19, 33, //
      17.5, 35.5, 14.5, 35, 12, 33.5, 9.5, 35, 6.5, 35.5, 5, 33, //
      3.5, 30, 3.5, 26, 5, 22,
    ],
    ToothKind.canine: [
      6, 21, //
      6, 13, 9, 3, 12, 1, 15, 3, 18, 13, 18, 21, //
      19.5, 25, 19, 29, 16.5, 32, 15, 34, 13.5, 35.5, 12, 36, //
      10.5, 35.5, 9, 34, 7.5, 32, 5, 29, 4.5, 25, 6, 21,
    ],
    ToothKind.incisor: [
      6.5, 20, //
      7, 12, 9.5, 3, 12, 1.5, 14.5, 3, 17, 12, 17.5, 20, //
      19, 25, 19, 30, 18.5, 34, 18.3, 35.3, 17.5, 35.8, 16.5, 35.8, //
      13.5, 35.8, 10.5, 35.8, 7.5, 35.8, 6.5, 35.8, 5.7, 35.3, 5.5, 34, //
      5, 30, 5, 25, 6.5, 20,
    ],
  };

  /// The gum line across the neck of the tooth: from, control, to (a quadratic curve).
  static const Map<ToothKind, List<double>> necks = {
    ToothKind.molar: [3, 22, 12, 25, 21, 22],
    ToothKind.premolar: [5, 22, 12, 24.5, 19, 22],
    ToothKind.canine: [6, 21, 12, 23.5, 18, 21],
    ToothKind.incisor: [6.5, 20, 12, 22.5, 17.5, 20],
  };

  /// [kind]'s outline scaled into [size]; [upper] false flips it so the root points down.
  static Path outline(ToothKind kind, Size size, {required bool upper}) {
    final p = outlines[kind]!;
    final o = _map(size, upper);
    final path = Path()..moveTo(o(p[0], p[1]).dx, o(p[0], p[1]).dy);
    for (var i = 2; i + 5 < p.length + 0; i += 6) {
      final a = o(p[i], p[i + 1]), b = o(p[i + 2], p[i + 3]), c = o(p[i + 4], p[i + 5]);
      path.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
    }
    return path..close();
  }

  static Path neck(ToothKind kind, Size size, {required bool upper}) {
    final n = necks[kind]!;
    final o = _map(size, upper);
    final from = o(n[0], n[1]), control = o(n[2], n[3]), to = o(n[4], n[5]);
    return Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(control.dx, control.dy, to.dx, to.dy);
  }

  static Offset Function(double, double) _map(Size size, bool upper) {
    final sx = size.width / width, sy = size.height / height;
    return (x, y) => Offset(x * sx, (upper ? y : height - y) * sy);
  }
}

/// Paints one tooth: filled with [fill], outlined with [stroke], with a faint gum line.
class ToothGlyphPainter extends CustomPainter {
  ToothGlyphPainter({required this.kind, required this.upper, required this.fill, required this.stroke, required this.neck});

  final ToothKind kind;
  final bool upper;
  final Color fill;
  final Color stroke;
  final Color neck;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = ToothGlyph.outline(kind, size, upper: upper);
    final line = (size.width / ToothGlyph.width * 1.4).clamp(0.8, 1.8);
    canvas
      ..drawPath(outline, Paint()..color = fill)
      ..drawPath(
        ToothGlyph.neck(kind, size, upper: upper),
        Paint()
          ..color = neck
          ..style = PaintingStyle.stroke
          ..strokeWidth = line * 0.8,
      )
      ..drawPath(
        outline,
        Paint()
          ..color = stroke
          ..style = PaintingStyle.stroke
          ..strokeWidth = line
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(ToothGlyphPainter old) => old.kind != kind || old.upper != upper || old.fill != fill || old.stroke != stroke || old.neck != neck;
}
