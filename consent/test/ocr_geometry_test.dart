import 'dart:ui';

import 'package:dental_consent/features/ocr/domain/box_geometry.dart';
import 'package:dental_consent/features/ocr/domain/ocr_models.dart';
import 'package:dental_consent/features/ocr/presentation/widgets/sheet_boxes_view.dart';
import 'package:flutter/painting.dart' show BoxFit, MatrixUtils;
import 'package:flutter_test/flutter_test.dart';

/// The box maths of the review and crop screens: normalised boxes to widget coordinates under fit and rotation.
void main() {
  void expectRect(Rect actual, Rect expected) {
    for (final (a, e) in [(actual.left, expected.left), (actual.top, expected.top), (actual.width, expected.width), (actual.height, expected.height)]) {
      expect(a, moreOrLessEquals(e, epsilon: 1e-9), reason: '$actual vs $expected');
    }
  }

  test('contain fit, portrait image in a wide box: centred horizontally, boxes scale with it', () {
    // 1200 × 1600 into 600 × 400: drawn 300 × 400, from x = 150.
    expect(fittedRect(const Size(1200, 1600), const Size(600, 400)), const Rect.fromLTWH(150, 0, 300, 400));
    final r = boxToWidget(const NormBox(0.5, 0.25, 0.5, 0.1), image: const Size(1200, 1600), widget: const Size(600, 400));
    expectRect(r, const Rect.fromLTWH(300, 100, 150, 40));
  });

  test('contain fit, wide image in a tall box: centred vertically', () {
    expect(fittedRect(const Size(2400, 1200), const Size(390, 600)), const Rect.fromLTWH(0, 202.5, 390, 195));
    expectRect(boxToWidget(const NormBox(0, 0, 1, 1), image: const Size(2400, 1200), widget: const Size(390, 600)), const Rect.fromLTWH(0, 202.5, 390, 195));
  });

  test('cover fit crops the overflow: the box lands outside the visible part where the image is cut', () {
    final r = boxToWidget(const NormBox(0, 0, 0.1, 0.1), image: const Size(1000, 1000), widget: const Size(400, 200), fit: BoxFit.cover);
    expectRect(r, const Rect.fromLTWH(0, -100, 40, 40));
  });

  test('rotation: a quarter turn clockwise moves the top-left corner to the top-right', () {
    expect(rotateBox(const NormBox(0, 0, 0.2, 0.1), 1), const NormBox(0.9, 0, 0.1, 0.2));
    expect(rotateBox(const NormBox(0.1, 0.2, 0.3, 0.4), 2), predicate<NormBox>((b) => (b.x - 0.6).abs() < 1e-9 && (b.y - 0.4).abs() < 1e-9 && b.w == 0.3));
    // Four turns, or -1 and 3, are the same.
    const b = NormBox(0.1, 0.2, 0.3, 0.4);
    final four = rotateBox(b, 4);
    expect(four, b);
    expect(rotateBox(b, -1), rotateBox(b, 3));
    expect(rotatedSize(const Size(1200, 1600), 1), const Size(1600, 1200));
  });

  test('rotation and fit together: a 1200 × 1600 sheet turned once, drawn in 800 × 600', () {
    // Turned it is 1600 × 1200, fitting 800 × 600 exactly. The name box on the left of the top band…
    const name = NormBox(0.1, 0.05, 0.5, 0.1);
    // …ends up on the right, as a tall box: x = 1 - 0.05 - 0.1 = 0.85, y = 0.1, w = 0.1, h = 0.5.
    final r = boxToWidget(name, image: const Size(1200, 1600), widget: const Size(800, 600), quarterTurns: 1);
    expectRect(r, const Rect.fromLTWH(680, 60, 80, 300));
  });

  test('widgetToBox is the reverse of the drawing for an unturned image, clamped to the image', () {
    const dest = Rect.fromLTWH(150, 0, 300, 400);
    final b = widgetToBox(const Rect.fromLTWH(300, 100, 150, 40), dest: dest);
    expect(b.x, moreOrLessEquals(0.5));
    expect(b.y, moreOrLessEquals(0.25));
    expect(b.w, moreOrLessEquals(0.5));
    expect(b.h, moreOrLessEquals(0.1));
    final clamped = widgetToBox(const Rect.fromLTWH(100, -20, 600, 500), dest: dest);
    expect(clamped, const NormBox(0, 0, 1, 1));
  });

  test('zoom brings the tapped box to the middle of the viewer, between 1× and 5×', () {
    const viewport = Size(400, 800);
    const box = Rect.fromLTWH(200, 100, 100, 20);
    final m = zoomOnto(box, viewport);
    final scale = m.getMaxScaleOnAxis();
    expect(scale, moreOrLessEquals(3.4)); // 400 × 0.85 / 100
    final centre = MatrixUtils.transformPoint(m, box.center);
    expect(centre.dx, moreOrLessEquals(200));
    expect(centre.dy, moreOrLessEquals(400));
    expect(zoomOnto(const Rect.fromLTWH(0, 0, 4, 4), viewport).getMaxScaleOnAxis(), 5);
    expect(zoomOnto(const Rect.fromLTWH(0, 0, 400, 800), viewport).getMaxScaleOnAxis(), 1);
  });
}
