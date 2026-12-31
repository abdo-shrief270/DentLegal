import 'dart:ui' show Rect, Size, Offset;

import 'package:flutter/painting.dart' show Alignment, BoxFit, applyBoxFit;

import 'ocr_models.dart';

/// Turns between 0 and 3 (clockwise quarter turns, as `RotatedBox` and the `image` package count them).
int normaliseTurns(int quarterTurns) => quarterTurns % 4;

/// The image's size once turned by [quarterTurns].
Size rotatedSize(Size image, int quarterTurns) => normaliseTurns(quarterTurns).isOdd ? Size(image.height, image.width) : image;

/// A normalised box on an image, moved to where it lies once the image is turned [quarterTurns] clockwise.
NormBox rotateBox(NormBox b, int quarterTurns) {
  var r = b;
  for (var i = 0; i < normaliseTurns(quarterTurns); i++) {
    // 90° clockwise: the left edge becomes the top; what was at the bottom moves to the left.
    r = NormBox(1 - r.y - r.h, r.x, r.h, r.w);
  }
  return r;
}

/// Where the whole of an image of [image] size is painted for [box] with [fit], centred. With a cropping fit
/// (`cover`) the rectangle is larger than [box] and its overflow is cut.
Rect fittedRect(Size image, Size box, {BoxFit fit = BoxFit.contain}) {
  if (image.isEmpty || box.isEmpty) return Rect.zero;
  final sizes = applyBoxFit(fit, image, box);
  // The painted scale, applied to the whole image (the source may be only the visible part).
  final scale = sizes.destination.width / sizes.source.width;
  return Alignment.center.inscribe(image * scale, Offset.zero & box);
}

/// A box normalised to the (unturned) image, in the coordinates of a widget of [widget] size that paints the image
/// turned [quarterTurns] clockwise with [fit].
Rect boxToWidget(NormBox b, {required Size image, required Size widget, int quarterTurns = 0, BoxFit fit = BoxFit.contain}) {
  final turned = rotateBox(b, quarterTurns);
  final dest = fittedRect(rotatedSize(image, quarterTurns), widget, fit: fit);
  return Rect.fromLTWH(dest.left + turned.x * dest.width, dest.top + turned.y * dest.height, turned.w * dest.width, turned.h * dest.height);
}

/// The reverse of [boxToWidget] for an unturned image: a widget rectangle back to a normalised box, clamped to the
/// image.
NormBox widgetToBox(Rect r, {required Rect dest}) {
  if (dest.isEmpty) return const NormBox(0, 0, 1, 1);
  final l = ((r.left - dest.left) / dest.width).clamp(0.0, 1.0);
  final t = ((r.top - dest.top) / dest.height).clamp(0.0, 1.0);
  final rr = ((r.right - dest.left) / dest.width).clamp(0.0, 1.0);
  final b = ((r.bottom - dest.top) / dest.height).clamp(0.0, 1.0);
  return NormBox(l, t, rr - l, b - t);
}
