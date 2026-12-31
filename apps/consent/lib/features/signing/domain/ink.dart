import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

/// The in-house ink engine of the signature pad (plan §8.1): no third-party signature package, so the behaviour is the
/// same on every platform. Pure Dart, unit-tested in test/signing_ink_test.dart.
///
/// What is kept is the drawing only: each point's position and the ink width there. Timing, speed and pressure are
/// used while a stroke is drawn to choose the width, then dropped; they never leave [InkStrokeBuilder].

/// One point of a stroke: where it is and how wide the ink is there, in logical pixels.
class InkSample {
  const InkSample(this.point, this.width);

  final Offset point;
  final double width;

  @override
  String toString() => 'InkSample(${point.dx.toStringAsFixed(1)}, ${point.dy.toStringAsFixed(1)}, w ${width.toStringAsFixed(2)})';
}

/// One stroke: the pen went down, moved through [samples], and lifted.
class InkStroke {
  const InkStroke(this.samples);

  final List<InkSample> samples;

  List<Offset> get points => [for (final s in samples) s.point];

  bool get isDot => samples.length == 1;
}

/// The ink: thin and black, between [min] and [max] logical pixels.
abstract final class InkWidth {
  static const double min = 1.2;
  static const double max = 2.6;

  /// Speed (logical px per ms) at which the line is at its thinnest.
  static const double fastSpeed = 3.0;

  /// The width for a [speed] (px/ms) and, for a stylus that reports it, a [pressure] in 0–1. Faster is a little
  /// thinner, harder a little wider; always within [min]–[max].
  static double of({required double speed, double? pressure}) {
    final fast = (speed / fastSpeed).clamp(0.0, 1.0);
    var w = max - (max - min) * fast * 0.8;
    if (pressure != null) w *= 0.7 + 0.6 * pressure.clamp(0.0, 1.0);
    return w.clamp(min, max);
  }
}

/// Builds one stroke from pointer samples while it is drawn. Points closer than [minDistance] to the last kept one are
/// skipped (jitter), the speed is low-pass filtered and the width eased, so the line varies slightly and smoothly.
/// Only the [InkSample]s come out of [build]: the times and pressures are not kept.
class InkStrokeBuilder {
  InkStrokeBuilder({this.minDistance = 0.8});

  final double minDistance;

  final List<InkSample> _samples = [];
  Duration? _lastTime;
  double _speed = 0;

  bool get isEmpty => _samples.isEmpty;

  /// A pointer sample at [time] (any monotonic clock), with the stylus [pressure] in 0–1 when the device reports one.
  /// Returns whether the point was kept.
  bool add(Offset point, Duration time, {double? pressure}) {
    if (_samples.isEmpty) {
      _samples.add(InkSample(point, InkWidth.of(speed: 0, pressure: pressure)));
      _lastTime = time;
      return true;
    }
    final last = _samples.last;
    final distance = (point - last.point).distance;
    if (distance < minDistance) return false;
    final dt = math.max(1, (time - (_lastTime ?? time)).inMicroseconds) / 1000;
    _speed = 0.6 * _speed + 0.4 * (distance / dt);
    final target = InkWidth.of(speed: _speed, pressure: pressure);
    _samples.add(InkSample(point, (0.7 * last.width + 0.3 * target).clamp(InkWidth.min, InkWidth.max)));
    _lastTime = time;
    return true;
  }

  /// The stroke so far (for drawing while the pen is down).
  InkStroke get current => InkStroke(List.unmodifiable(_samples));

  InkStroke build() => current;
}

/// One cubic Bézier piece between two sampled points.
class CubicSegment {
  const CubicSegment(this.start, this.control1, this.control2, this.end);

  final Offset start;
  final Offset control1;
  final Offset control2;
  final Offset end;

  /// The point at [t] in 0–1.
  Offset at(double t) {
    final u = 1 - t;
    return start * (u * u * u) + control1 * (3 * u * u * t) + control2 * (3 * u * t * t) + end * (t * t * t);
  }
}

/// Curve fitting that keeps the drawn shape: a Catmull-Rom spline through every sampled point, as cubic Béziers. The
/// curve passes exactly through each point and never reshapes the drawing; points on a straight line stay on it.
abstract final class InkSmoothing {
  static List<CubicSegment> segments(List<Offset> points) {
    if (points.length < 2) return const [];
    return [
      for (var i = 0; i < points.length - 1; i++)
        () {
          final p0 = points[i == 0 ? 0 : i - 1];
          final p1 = points[i];
          final p2 = points[i + 1];
          final p3 = points[i + 2 < points.length ? i + 2 : points.length - 1];
          return CubicSegment(p1, p1 + (p2 - p0) / 6, p2 - (p3 - p1) / 6, p2);
        }(),
    ];
  }
}

/// How much ink there is: the total length of the strokes and the box around them.
class InkMetrics {
  const InkMetrics({required this.length, required this.bounds, required this.points});

  final double length;
  final Rect bounds;
  final int points;

  static InkMetrics of(List<InkStroke> strokes) {
    var length = 0.0;
    var points = 0;
    Rect? bounds;
    for (final stroke in strokes) {
      final pts = stroke.points;
      points += pts.length;
      for (var i = 0; i < pts.length; i++) {
        final p = pts[i];
        bounds = bounds == null ? Rect.fromLTRB(p.dx, p.dy, p.dx, p.dy) : bounds.expandToInclude(Rect.fromLTRB(p.dx, p.dy, p.dx, p.dy));
        if (i > 0) length += (p - pts[i - 1]).distance;
      }
    }
    return InkMetrics(length: length, bounds: bounds ?? Rect.zero, points: points);
  }
}

/// The result of the minimum-content check.
enum SignatureCheck {
  ok,

  /// Nothing drawn.
  blank,

  /// Too little ink: the strokes are too short.
  tooShort,

  /// The drawing is too small: its box is too narrow or too flat.
  tooSmall,
}

/// The minimum-content rule on the device, mirroring the server's check of the PNG (contract §11: ink spanning at least
/// 20 % of the width and 10 % of the height, in at least 3 cells of an 8 × 4 grid, with enough ink). The device asks for
/// a little more than the server, so a drawing it accepts is not refused after the upload. Thresholds are fractions of
/// the pad, so a phone and an iPad ask for the same drawing.
abstract final class SignatureRules {
  /// Total ink length, as a fraction of the pad's width.
  static const minLengthOfWidth = 0.6;

  /// The box around the ink, as fractions of the pad (server: 0.2 and 0.1).
  static const minBoxWidthOfWidth = 0.22;
  static const minBoxHeightOfHeight = 0.12;

  /// And never less than this many logical pixels tall.
  static const minBoxHeight = 12.0;

  /// Cells of an 8 × 4 grid over the pad the ink must reach (server: 3).
  static const minCells = 3;

  static SignatureCheck check(List<InkStroke> strokes, Size pad) {
    final m = InkMetrics.of(strokes);
    if (m.points == 0 || m.length < 1) return SignatureCheck.blank;
    if (m.length < pad.width * minLengthOfWidth) return SignatureCheck.tooShort;
    if (m.bounds.width < pad.width * minBoxWidthOfWidth || m.bounds.height < math.max(minBoxHeight, pad.height * minBoxHeightOfHeight)) {
      return SignatureCheck.tooSmall;
    }
    final cells = <int>{
      for (final stroke in strokes)
        for (final p in stroke.points)
          (p.dy / pad.height * SignatureImageRules.gridRows).floor().clamp(0, SignatureImageRules.gridRows - 1) * SignatureImageRules.gridColumns +
              (p.dx / pad.width * SignatureImageRules.gridColumns).floor().clamp(0, SignatureImageRules.gridColumns - 1),
    };
    if (cells.length < minCells) return SignatureCheck.tooSmall;
    return SignatureCheck.ok;
  }
}

/// The server's check of an uploaded image (`SignatureImage` in the back end, contract §11), shared by the fake back
/// end. The image is 1,600–4,000 × 300–2,000 px; the ink check runs on a copy shrunk to [workWidth] px wide by area
/// averaging and flattened on white, where ink is luminance below 200.
abstract final class SignatureImageRules {
  static const minWidth = 1600;
  static const maxWidth = 4000;
  static const minHeight = 300;
  static const maxHeight = 2000;
  static const maxBytes = 2 * 1024 * 1024;
  static const workWidth = 400;
  static const inkLuminance = 200;
  static const maxInkShare = 0.5;
  static const minInkShareBlank = 0.0005;
  static const minInkShare = 0.003;
  static const minBoxWidthShare = 0.2;
  static const minBoxHeightShare = 0.1;
  static const gridColumns = 8;
  static const gridRows = 4;
  static const minCells = 3;

  /// How a pad of [pad] logical size is drawn into the exported PNG [width] px wide: the pad is scaled to that width,
  /// and the image height kept within [minHeight]–[maxHeight] so the server accepts it. A very flat pad gets white
  /// space above and below; a tall one is scaled down to [maxHeight] and centred across the width. Returns the image
  /// size, the scale applied to the strokes and their offset in pixels.
  static ({int width, int height, double scale, double dx, double dy}) exportGeometry(double padWidth, double padHeight, {int width = minWidth}) {
    final w = padWidth <= 0 ? 400.0 : padWidth;
    final h = padHeight <= 0 ? 200.0 : padHeight;
    var scale = width / w;
    final natural = (h * scale).round();
    final height = natural.clamp(minHeight, maxHeight);
    if (natural > maxHeight) scale = maxHeight / h;
    final dx = (width - w * scale) / 2;
    final dy = (height - h * scale) / 2;
    return (width: width, height: height, scale: scale, dx: dx, dy: dy);
  }

  /// [luminance] of each pixel of the working copy ([width] × [height]). Null when it passes, else the
  /// `details.reason`: `bad_image` (more than half dark: not on white), `blank`, `too_small`.
  static String? check({required int width, required int height, required double Function(int x, int y) luminance}) {
    var ink = 0;
    var left = width, top = height, right = -1, bottom = -1;
    final cells = <int>{};
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (luminance(x, y) >= inkLuminance) continue;
        ink++;
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
        cells.add((y * gridRows ~/ height) * gridColumns + (x * gridColumns ~/ width));
      }
    }
    final share = ink / (width * height);
    if (share > maxInkShare) return 'bad_image';
    if (share < minInkShareBlank) return 'blank';
    if (share < minInkShare || cells.length < minCells || right - left + 1 < width * minBoxWidthShare || bottom - top + 1 < height * minBoxHeightShare) {
      return 'too_small';
    }
    return null;
  }
}
