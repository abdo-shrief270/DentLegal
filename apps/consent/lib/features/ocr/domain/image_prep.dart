import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'ocr_models.dart';

/// The upload limits of docs/dental-consent-api.md §7: long edge reduced to 2,400 px, JPEG at about 85, 10 MB at most.
abstract final class OcrImageLimits {
  static const maxLongEdge = 2400;
  static const jpegQuality = 85;
  static const maxUploadBytes = 10 * 1024 * 1024;

  /// Lower qualities tried, in order, when a sheet is still over [maxUploadBytes] at [jpegQuality].
  static const fallbackQualities = [75, 65, 55];

  /// The largest file accepted from the camera or the file chooser, before it is reduced.
  static const maxSourceBytes = 40 * 1024 * 1024;
}

/// A JPEG in memory with its pixel size. The app's own copy: EXIF (orientation, location, device) is dropped.
class SheetImage {
  const SheetImage(this.bytes, this.width, this.height);

  final Uint8List bytes;
  final int width;
  final int height;

  int get longEdge => math.max(width, height);
}

/// The picked file can't be decoded (not an image, or a format the app can't read).
class SheetImageUnreadable implements Exception {
  const SheetImageUnreadable();
}

/// The picked file is too large to process, or the result is still over 10 MB.
class SheetImageTooLarge implements Exception {
  const SheetImageTooLarge();
}

/// What the user chose on the crop screen: quarter turns (clockwise), the crop normalised to the turned image, and
/// whether to enhance (greyscale and contrast).
class SheetEdit {
  const SheetEdit({this.quarterTurns = 0, this.crop = const NormBox(0, 0, 1, 1), this.enhance = false});

  final int quarterTurns;
  final NormBox crop;
  final bool enhance;
}

/// Everything below is pure and synchronous, so it runs in `compute` (a background isolate on mobile and desktop).

/// The picked file as the app's working copy: the camera's orientation applied, EXIF dropped, the long edge reduced
/// to [OcrImageLimits.maxLongEdge], re-encoded as JPEG. Later steps work on this smaller copy.
SheetImage prepareWorkingImage(Uint8List source) {
  if (source.length > OcrImageLimits.maxSourceBytes) throw const SheetImageTooLarge();
  final decoded = _decode(source);
  final upright = img.bakeOrientation(decoded);
  final reduced = reduceLongEdge(upright, OcrImageLimits.maxLongEdge);
  return encodeWithinLimit(reduced, quality: 92);
}

/// The file sent to the server: turned, cropped, optionally enhanced, the long edge at most 2,400 px, JPEG ~85,
/// at most 10 MB.
SheetImage renderForUpload((Uint8List, SheetEdit) args) {
  final (bytes, edit) = args;
  var image = img.bakeOrientation(_decode(bytes));
  final turns = edit.quarterTurns % 4;
  if (turns != 0) image = img.copyRotate(image, angle: 90 * turns);
  image = cropNormalised(image, edit.crop);
  if (edit.enhance) image = enhance(image);
  image = reduceLongEdge(image, OcrImageLimits.maxLongEdge);
  return encodeWithinLimit(image);
}

/// A smaller enhanced copy for the crop screen's preview.
SheetImage enhancedPreviewOf(Uint8List bytes) {
  final image = reduceLongEdge(_decode(bytes), 1400);
  return encodeWithinLimit(enhance(image), quality: 80);
}

img.Image _decode(Uint8List bytes) {
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } on Object {
    throw const SheetImageUnreadable();
  }
  if (decoded == null || decoded.width < 2 || decoded.height < 2) throw const SheetImageUnreadable();
  return decoded;
}

/// The image with its long edge at most [maxEdge]; smaller images are not enlarged.
img.Image reduceLongEdge(img.Image image, int maxEdge) {
  final long = math.max(image.width, image.height);
  if (long <= maxEdge) return image;
  return image.width >= image.height
      ? img.copyResize(image, width: maxEdge, interpolation: img.Interpolation.average)
      : img.copyResize(image, height: maxEdge, interpolation: img.Interpolation.average);
}

/// The part of [image] inside [crop] (normalised), at least 1 × 1 px.
img.Image cropNormalised(img.Image image, NormBox crop) {
  if (crop.x <= 0 && crop.y <= 0 && crop.w >= 1 && crop.h >= 1) return image;
  final x = (crop.x * image.width).round().clamp(0, image.width - 1);
  final y = (crop.y * image.height).round().clamp(0, image.height - 1);
  final w = (crop.w * image.width).round().clamp(1, image.width - x);
  final h = (crop.h * image.height).round().clamp(1, image.height - y);
  return img.copyCrop(image, x: x, y: y, width: w, height: h);
}

/// «تحسين»: greyscale, then stronger contrast, so faint print and shadows read better.
img.Image enhance(img.Image image) => img.contrast(img.grayscale(img.Image.from(image)), contrast: 150);

/// JPEG at [quality], stepping down through [OcrImageLimits.fallbackQualities] while over [maxBytes]. No EXIF.
SheetImage encodeWithinLimit(img.Image image, {int quality = OcrImageLimits.jpegQuality, int maxBytes = OcrImageLimits.maxUploadBytes}) {
  final clean = img.Image.from(image)..exif = img.ExifData();
  for (final q in [quality, ...OcrImageLimits.fallbackQualities.where((f) => f < quality)]) {
    final bytes = img.encodeJpg(clean, quality: q);
    if (bytes.length <= maxBytes) return SheetImage(bytes, clean.width, clean.height);
  }
  throw const SheetImageTooLarge();
}
