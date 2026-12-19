import 'dart:typed_data';

import 'package:dental_consent/features/ocr/domain/image_prep.dart';
import 'package:dental_consent/features/ocr/domain/ocr_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// The capture step's image work: the long edge at most 2,400 px, JPEG ~85 within 10 MB, turn, crop, enhance, no EXIF.
void main() {
  img.Image solid(int w, int h, {int r = 200, int g = 40, int b = 40}) => img.Image(width: w, height: h)..clear(img.ColorRgb8(r, g, b));

  test('a wide photo is reduced to a 2,400 px long edge, keeping the aspect', () {
    final out = reduceLongEdge(solid(3000, 1000), OcrImageLimits.maxLongEdge);
    expect((out.width, out.height), (2400, 800));
    final tall = reduceLongEdge(solid(900, 3600), OcrImageLimits.maxLongEdge);
    expect((tall.width, tall.height), (600, 2400));
  });

  test('a small photo is not enlarged', () {
    final out = reduceLongEdge(solid(1000, 500), OcrImageLimits.maxLongEdge);
    expect((out.width, out.height), (1000, 500));
  });

  test('the upload is a JPEG within the limits, even from a large PNG', () {
    final png = Uint8List.fromList(img.encodePng(solid(3200, 2400)));
    final out = renderForUpload((png, const SheetEdit()));
    expect(out.longEdge, 2400);
    expect(out.bytes.length, lessThanOrEqualTo(OcrImageLimits.maxUploadBytes));
    expect(img.JpegDecoder().isValidFile(out.bytes), isTrue);
    final decoded = img.decodeJpg(out.bytes)!;
    expect((decoded.width, decoded.height), (2400, 1800));
  });

  test('the quality steps down while over the size limit, and gives up below the last step', () {
    // Noise compresses badly, so the size depends on the quality.
    final noisy = img.Image(width: 300, height: 300);
    var seed = 7;
    for (final p in noisy) {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      p.setRgb(seed % 256, (seed >> 8) % 256, (seed >> 16) % 256);
    }
    final at85 = img.encodeJpg(noisy, quality: 85).length;
    final at55 = img.encodeJpg(noisy, quality: 55).length;
    final mid = encodeWithinLimit(noisy, maxBytes: at85 - 1);
    expect(mid.bytes.length, lessThan(at85));
    expect(() => encodeWithinLimit(noisy, maxBytes: at55 - 1), throwsA(isA<SheetImageTooLarge>()));
  });

  test('turn then crop: the crop is normalised to the turned image', () {
    // 400 × 200, left half red, right half blue.
    final src = img.Image(width: 400, height: 200);
    for (final p in src) {
      p.x < 200 ? p.setRgb(255, 0, 0) : p.setRgb(0, 0, 255);
    }
    final png = Uint8List.fromList(img.encodePng(src));
    // A quarter turn clockwise puts the left (red) half on top; keep the top half.
    final out = renderForUpload((png, const SheetEdit(quarterTurns: 1, crop: NormBox(0, 0, 1, 0.5))));
    expect((out.width, out.height), (200, 200));
    final px = img.decodeJpg(out.bytes)!.getPixel(100, 100);
    expect(px.r, greaterThan(200));
    expect(px.b, lessThan(60));
  });

  test('enhance makes the image grey', () {
    final out = renderForUpload((Uint8List.fromList(img.encodePng(solid(100, 80))), const SheetEdit(enhance: true)));
    final px = img.decodeJpg(out.bytes)!.getPixel(50, 40);
    expect((px.r - px.g).abs(), lessThan(6));
    expect((px.g - px.b).abs(), lessThan(6));
  });

  test('the working copy drops EXIF (location, device) and applies the orientation', () {
    final photo = solid(300, 100)
      ..exif.imageIfd.orientation = 6
      ..exif.imageIfd['Make'] = img.IfdValueAscii('SyntheticCam');
    final out = prepareWorkingImage(Uint8List.fromList(img.encodeJpg(photo)));
    expect((out.width, out.height), (100, 300));
    final decoded = img.decodeJpg(out.bytes)!;
    expect(decoded.exif.imageIfd.hasOrientation, isFalse);
    expect(decoded.exif.imageIfd['Make'], isNull);
  });

  test('a file that is not an image is refused', () {
    expect(() => prepareWorkingImage(Uint8List.fromList(List.filled(64, 7))), throwsA(isA<SheetImageUnreadable>()));
  });
}
