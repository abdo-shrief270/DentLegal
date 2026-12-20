import 'dart:typed_data';

import 'package:dentlegal/features/case_wizard/data/device_document_picker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Uint8List bytes(List<int> head) => Uint8List.fromList([...head, 0, 0, 0, 0]);

  test('reads the image type from the bytes, whatever the name says', () {
    expect(DeviceDocumentPicker.imageMime(bytes([0xFF, 0xD8, 0xFF, 0xE0])), 'image/jpeg');
    expect(DeviceDocumentPicker.imageMime(bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])), 'image/png');
    // HEIC («....ftypheic») and WebP («RIFF....WEBP») are not accepted by the API.
    expect(DeviceDocumentPicker.imageMime(bytes([0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70, 0x68, 0x65, 0x69, 0x63])), isNull);
    expect(DeviceDocumentPicker.imageMime(bytes([0x52, 0x49, 0x46, 0x46, 1, 2, 3, 4, 0x57, 0x45, 0x42, 0x50])), isNull);
    expect(DeviceDocumentPicker.imageMime(Uint8List(2)), isNull);
  });

  test('names the file after its real type', () {
    expect(DeviceDocumentPicker.withExtension('IMG_1234.HEIC', 'jpg'), 'IMG_1234.jpg');
    expect(DeviceDocumentPicker.withExtension('scan.png', 'png'), 'scan.png');
    expect(DeviceDocumentPicker.withExtension('photo', 'jpg'), 'photo.jpg');
    expect(DeviceDocumentPicker.withExtension('.hidden', 'jpg'), '.hidden.jpg');
  });

  test('an unsupported image explains what to pick', () {
    expect(const UnsupportedImage().toString(), contains('JPG أو PNG'));
  });
}
