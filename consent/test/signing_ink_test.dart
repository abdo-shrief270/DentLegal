import 'dart:math' as math;
import 'dart:ui';

import 'package:dental_consent/features/signing/domain/ink.dart';
import 'package:flutter_test/flutter_test.dart';

/// The ink engine: smoothing through the sampled points, the width rules, and the minimum-content checks on the device
/// and of the image (the fake back end's mirror of the server).
void main() {
  group('smoothing', () {
    test('passes exactly through every sampled point, one segment between each pair', () {
      final points = [const Offset(0, 0), const Offset(10, 5), const Offset(25, -3), const Offset(40, 12), const Offset(52, 0)];
      final segments = InkSmoothing.segments(points);
      expect(segments, hasLength(points.length - 1));
      for (final (i, s) in segments.indexed) {
        expect(s.start, points[i]);
        expect(s.end, points[i + 1]);
        expect(s.at(0), points[i]);
        expect(s.at(1), points[i + 1]);
      }
    });

    test('keeps a straight line straight (no reshaping)', () {
      final points = [for (var i = 0; i < 6; i++) Offset(i * 10.0, i * 5.0)];
      for (final s in InkSmoothing.segments(points)) {
        for (final t in [0.25, 0.5, 0.75]) {
          final p = s.at(t);
          expect(p.dy, closeTo(p.dx / 2, 1e-9));
        }
      }
    });

    test('stays close to the drawn polyline: no overshoot beyond a fraction of the step', () {
      // A zig-zag with 10 px steps: the curve may round the corners but stays near the points.
      final points = [for (var i = 0; i < 12; i++) Offset(i * 10.0, i.isEven ? 0 : 10)];
      for (final s in InkSmoothing.segments(points)) {
        for (var t = 0.0; t <= 1; t += 0.1) {
          final p = s.at(t);
          expect(p.dy, inInclusiveRange(-2.0, 12.0));
          expect(p.dx, inInclusiveRange(s.start.dx - 0.01, s.end.dx + 0.01));
        }
      }
    });

    test('the curve is continuous in direction at each sampled point (smooth joins)', () {
      final points = [const Offset(0, 0), const Offset(10, 10), const Offset(20, 5), const Offset(30, 15)];
      final segments = InkSmoothing.segments(points);
      for (var i = 0; i < segments.length - 1; i++) {
        final inDir = segments[i].end - segments[i].control2;
        final outDir = segments[i + 1].control1 - segments[i + 1].start;
        // Catmull-Rom tangents: the same direction on both sides of the joint.
        expect(inDir.direction, closeTo(outDir.direction, 1e-9));
      }
    });

    test('fewer than two points: nothing to curve', () {
      expect(InkSmoothing.segments(const []), isEmpty);
      expect(InkSmoothing.segments(const [Offset(1, 1)]), isEmpty);
    });
  });

  group('width', () {
    test('thin black ink between 1.2 and 2.6, thinner when faster', () {
      final slow = InkWidth.of(speed: 0);
      final fast = InkWidth.of(speed: 10);
      expect(slow, lessThanOrEqualTo(2.6));
      expect(fast, greaterThanOrEqualTo(1.2));
      expect(fast, lessThan(slow));
      for (final speed in <double>[0, 0.5, 1, 2, 5, 100]) {
        for (final pressure in [null, 0.0, 0.5, 1.0, 3.0]) {
          expect(InkWidth.of(speed: speed, pressure: pressure), inInclusiveRange(1.2, 2.6));
        }
      }
    });

    test('a stylus pressing harder draws a little wider', () {
      expect(InkWidth.of(speed: 1.5, pressure: 1), greaterThan(InkWidth.of(speed: 1.5, pressure: 0.1)));
    });

    test('the builder skips jitter, eases the width and keeps only positions and widths', () {
      final b = InkStrokeBuilder();
      expect(b.add(const Offset(0, 0), Duration.zero), isTrue);
      expect(b.add(const Offset(0.3, 0.2), const Duration(milliseconds: 4)), isFalse, reason: 'closer than the jitter distance');
      var x = 0.0;
      for (var i = 1; i <= 30; i++) {
        x += 8;
        b.add(Offset(x, 0), Duration(milliseconds: i * 2));
      }
      final stroke = b.build();
      expect(stroke.samples, hasLength(31));
      final widths = [for (final s in stroke.samples) s.width];
      for (final w in widths) {
        expect(w, inInclusiveRange(1.2, 2.6));
      }
      // Speeding up thins the line gradually, without jumps.
      expect(widths.last, lessThan(widths.first));
      for (var i = 1; i < widths.length; i++) {
        expect((widths[i] - widths[i - 1]).abs(), lessThan(0.5));
      }
    });
  });

  group('minimum content (device)', () {
    const pad = Size(350, 220);

    InkStroke line(Offset from, Offset to, {int steps = 20}) => InkStroke([for (var i = 0; i <= steps; i++) InkSample(Offset.lerp(from, to, i / steps)!, 2)]);

    InkStroke wave({double width = 240, double height = 60, Offset origin = const Offset(50, 80)}) =>
        InkStroke([for (var i = 0; i <= 60; i++) InkSample(origin + Offset(width * i / 60, height / 2 * (1 + math.sin(i / 60 * math.pi * 4))), 2)]);

    test('nothing drawn is blank', () {
      expect(SignatureRules.check(const [], pad), SignatureCheck.blank);
      expect(
        SignatureRules.check(const [
          InkStroke([InkSample(Offset(5, 5), 2)]),
        ], pad),
        SignatureCheck.blank,
      );
    });

    test('a short tick is too short', () {
      expect(SignatureRules.check([line(const Offset(100, 100), const Offset(140, 120))], pad), SignatureCheck.tooShort);
    });

    test('a long but flat scribble is too small', () {
      // Long enough (back and forth), but only 6 px tall.
      final flat = InkStroke([for (var i = 0; i <= 80; i++) InkSample(Offset(100 + (i.isEven ? 0 : 80), 100 + (i % 4) * 2.0), 2)]);
      expect(SignatureRules.check([flat], pad), SignatureCheck.tooSmall);
    });

    test('a narrow tall scribble is too small', () {
      final narrow = InkStroke([for (var i = 0; i <= 40; i++) InkSample(Offset(100 + (i % 3) * 4.0, i.isEven ? 40 : 180), 2)]);
      expect(SignatureRules.check([narrow], pad), SignatureCheck.tooSmall);
    });

    test('a real-size signature passes', () {
      expect(SignatureRules.check([wave()], pad), SignatureCheck.ok);
      expect(SignatureRules.check([wave(width: 120), line(const Offset(200, 100), const Offset(300, 70))], pad), SignatureCheck.ok);
    });

    test('ink crowded into fewer than three cells of the 8 × 4 grid is too small', () {
      // A tall zig-zag inside one column of the grid, long enough and tall enough, but 80 px wide (two cells at most).
      const wide = Size(350, 220);
      final zig = InkStroke([for (var i = 0; i <= 40; i++) InkSample(Offset(i.isEven ? 1 : 80, 1 + i * 1.3), 2)]);
      expect(SignatureRules.check([zig], wide), SignatureCheck.tooSmall);
    });

    test('the same drawing scaled to a wider pad asks for the same proportion', () {
      expect(SignatureRules.check([wave(width: 150)], const Size(700, 260)), SignatureCheck.tooShort);
    });
  });

  group('minimum content (image, as the server checks it)', () {
    // On the 400 px working copy; ink is luminance below 200.
    String? check(int w, int h, bool Function(int x, int y) ink) => SignatureImageRules.check(width: w, height: h, luminance: (x, y) => ink(x, y) ? 0 : 255);

    test('white is blank; under 0.05 % ink is blank', () {
      expect(check(400, 200, (_, _) => false), 'blank');
      expect(check(400, 200, (x, y) => x < 5 && y < 5), 'blank');
    });

    test('more than half dark is not on white: bad image', () => expect(check(400, 200, (x, y) => y < 150), 'bad_image'));

    test('too little ink, too narrow, too flat or in too few cells is too small', () {
      // 0.1 % ink.
      expect(check(400, 200, (x, y) => y == 100 && x >= 100 && x < 180), 'too_small');
      // A thick blob in one corner: enough ink, but narrow and in one cell.
      expect(check(400, 200, (x, y) => x < 40 && y < 40), 'too_small');
      // A long flat line, 2 px tall.
      expect(check(400, 200, (x, y) => x > 40 && x < 360 && (y == 100 || y == 101)), 'too_small');
    });

    test('a signature-like band across the box passes', () {
      expect(check(400, 200, (x, y) => x > 40 && x < 360 && y > 60 && y < 140 && (x + y) % 7 == 0), isNull);
    });
  });
}
