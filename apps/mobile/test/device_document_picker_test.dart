import 'dart:typed_data';

import 'package:dentlegal/features/case_wizard/data/device_document_picker.dart';
import 'package:dentlegal/features/case_wizard/domain/document_picker.dart';
import 'package:dentlegal/features/cases/domain/case_models.dart';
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

  group('an import from the photo library', () {
    final jpeg = bytes([0xFF, 0xD8, 0xFF, 0xE0]);
    final png = bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
    final heic = bytes([0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70, 0x68, 0x65, 0x69, 0x63]);
    final huge = Uint8List(DeviceDocumentPicker.maxBytes + 1)..setAll(0, [0xFF, 0xD8, 0xFF]);

    test('turns each photo into its own image document', () {
      final result = DeviceDocumentPicker.build([('IMG_1.HEIC', jpeg), ('IMG_2.png', png), ('IMG_3', jpeg)], isPdf: false);
      expect(result.failures, isEmpty);
      expect(result.skipped, 0);
      expect(result.documents.map((d) => d.name), ['IMG_1.jpg', 'IMG_2.png', 'IMG_3.jpg']);
      expect(result.documents.map((d) => d.mime), ['image/jpeg', 'image/png', 'image/jpeg']);
      expect(result.documents.every((d) => d.isImage && d.pages == 1 && d.kind == DocumentKind.other), isTrue);
      expect(result.documents.map((d) => d.id).toSet(), hasLength(3), reason: 'separate documents');
    });

    test('reports a photo too large or in another format and keeps the others', () {
      final result = DeviceDocumentPicker.build([('a.jpg', jpeg), ('big.jpg', huge), ('b.heic', heic), ('c.png', png)], isPdf: false);
      expect(result.documents.map((d) => d.name), ['a.jpg', 'c.png']);
      expect(result.failures, const [PickFailure('big.jpg', PickFailureReason.tooLarge), PickFailure('b.heic', PickFailureReason.unsupported)]);
    });

    test('attaches at most the limit and counts the rest', () {
      final result = DeviceDocumentPicker.build([for (var i = 0; i < 12; i++) ('p$i.jpg', jpeg)], isPdf: false);
      expect(result.documents, hasLength(maxPhotosPerPick));
      expect(result.skipped, 2);
      expect(DeviceDocumentPicker.build([for (var i = 0; i < 4; i++) ('p$i.jpg', jpeg)], isPdf: false, max: 3).skipped, 1);
    });

    test('a PDF over 20 MB is refused like before', () {
      final pdf = Uint8List(DeviceDocumentPicker.maxBytes + 1)..setAll(0, '%PDF-'.codeUnits);
      final result = DeviceDocumentPicker.build([('big.pdf', pdf)], isPdf: true);
      expect(result.documents, isEmpty);
      expect(result.summary(photos: false), 'تعذّر إرفاق الملف: الحجم أكبر من 20 م.ب.');
    });
  });

  group('what the dentist is told', () {
    CaseDocument doc(int i) => CaseDocument(id: 'd$i', ref: '', name: 'p$i.jpg', kind: DocumentKind.other, pages: 1, sizeLabel: '1 م.ب');

    test('nothing for a cancel or one file', () {
      expect(const PickResult.cancelled().summary(photos: true), isNull);
      expect(PickResult.single(doc(1)).summary(photos: true), isNull);
    });

    test('how many were attached, and why the others were not', () {
      expect(PickResult(documents: [doc(1), doc(2), doc(3)]).summary(photos: true), 'تم إرفاق 3 صور.');
      expect(
        PickResult(documents: [doc(1), doc(2), doc(3)], failures: const [PickFailure('big.jpg', PickFailureReason.tooLarge)]).summary(photos: true),
        'تم إرفاق 3 صور، وتعذّر إرفاق صورة واحدة: الحجم أكبر من 20 م.ب.',
      );
      expect(
        const PickResult(failures: [PickFailure('a', PickFailureReason.tooLarge), PickFailure('b', PickFailureReason.unsupported)]).summary(photos: true),
        'تعذّر إرفاق صورتين: الحجم أكبر من 20 م.ب، الصيغة غير مدعومة، اختر JPG أو PNG.',
      );
    });

    test('the photos left out over the limit', () {
      final ten = PickResult(documents: [for (var i = 0; i < 10; i++) doc(i)], skipped: 2);
      expect(ten.summary(photos: true), 'تم إرفاق 10 صور. يمكن إرفاق 10 صور في كل مرة، فلم يُرفق 2 منها.');
      expect(
        PickResult(documents: [doc(1), doc(2)], skipped: 3).summary(photos: true, limit: 2),
        'تم إرفاق صورتين. الحد الأقصى 15 مستندًا لكل قضية، فلم يُرفق 3 منها.',
      );
    });

    test('Arabic counts', () {
      expect([1, 2, 3, 10, 11].map(PickResult.photoCount), ['صورة واحدة', 'صورتين', '3 صور', '10 صور', '11 صورة']);
    });
  });
}
