import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';

import '../../cases/data/api_mappers.dart';
import '../../cases/domain/case_models.dart';
import '../domain/document_picker.dart';

/// Real files from the device: a PDF from Files, a photo taken with the camera (the scanner source, until the native
/// document scanner is added, plan §6.5), or several photos from the photo library («استيراد من الاستوديو»), each its
/// own document. Size and type limits match the API (20 MB; PDF, JPEG, PNG): an image's type is read from its bytes,
/// since a library can hold HEIC or WebP under any name. A file over the limits is reported in the result without
/// dropping the others picked with it.
///
/// Files are read into memory (at most 20 MB each) and uploaded from there: a browser gives no file path, so the
/// dentist web app and the phone app share one upload path. On the web the photo source opens the file chooser
/// (images only, several at once).
class DeviceDocumentPicker implements DocumentPicker {
  static const maxBytes = 20 * 1024 * 1024;

  @override
  Future<PickResult> pick(PickSource source, {int max = maxPhotosPerPick}) async {
    if (max < 1) return const PickResult.cancelled();
    final files = switch (source) {
      PickSource.pdf => await _pdf(),
      PickSource.scanner => await _photo(ImageSource.camera),
      PickSource.photo => await _library(max),
    };
    return build(files, isPdf: source == PickSource.pdf, max: max);
  }

  /// Turns the picked files into documents, at most [max]: the rest are counted as skipped, and a file too large or
  /// in another format becomes a failure.
  static PickResult build(List<(String, Uint8List)> files, {required bool isPdf, int max = maxPhotosPerPick}) {
    final documents = <CaseDocument>[];
    final failures = <PickFailure>[];
    for (final (name, bytes) in files.take(max)) {
      if (bytes.length > maxBytes) {
        failures.add(PickFailure(name, PickFailureReason.tooLarge));
        continue;
      }
      final mime = isPdf ? 'application/pdf' : imageMime(bytes);
      if (mime == null) {
        failures.add(PickFailure(name, PickFailureReason.unsupported));
        continue;
      }
      documents.add(
        CaseDocument(
          id: 'local-${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 20)}',
          ref: '',
          name: isPdf ? name : withExtension(name, mime == 'image/png' ? 'png' : 'jpg'),
          kind: DocumentKind.other,
          pages: isPdf ? pdfPages(bytes) : 1,
          sizeLabel: ApiMappers.sizeLabel(bytes.length),
          isImage: !isPdf,
          bytes: bytes,
          mime: mime,
        ),
      );
    }
    return PickResult(documents: documents, failures: failures, skipped: files.length > max ? files.length - max : 0);
  }

  Future<List<(String, Uint8List)>> _pdf() async {
    final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf']);
    if (files.isEmpty) return const [];
    final f = files.first;
    return [(f.name, await f.readAsBytes())];
  }

  /// `imageQuality` makes the plugin re-encode the photo (as JPEG on iOS, which turns HEIC into JPEG).
  Future<List<(String, Uint8List)>> _photo(ImageSource source) async {
    final shot = await ImagePicker().pickImage(source: kIsWeb ? ImageSource.gallery : source, imageQuality: 85, maxWidth: 2400);
    return shot == null ? const [] : [await _read(shot)];
  }

  /// The system photo picker with several selections (no permission needed on Android 13+ or iOS 14+), re-encoded
  /// like a camera photo. `limit` caps the selection where the platform supports it; [build] caps it everywhere else.
  Future<List<(String, Uint8List)>> _library(int max) async {
    final picker = ImagePicker();
    if (max == 1) {
      final one = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 2400);
      return one == null ? const [] : [await _read(one)];
    }
    final shots = await picker.pickMultiImage(imageQuality: 85, maxWidth: 2400, limit: max);
    return [for (final s in shots) await _read(s)];
  }

  static Future<(String, Uint8List)> _read(XFile shot) async {
    final name = shot.name.isEmpty ? 'photo-${DateTime.now().millisecondsSinceEpoch}.jpg' : shot.name;
    return (name, await shot.readAsBytes());
  }

  /// `image/jpeg` or `image/png` from the file's first bytes; null for any other format (HEIC, WebP, GIF…).
  static String? imageMime(Uint8List bytes) {
    bool starts(List<int> sig) => bytes.length >= sig.length && Iterable<int>.generate(sig.length).every((i) => bytes[i] == sig[i]);
    if (starts(const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
    if (starts(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) return 'image/png';
    return null;
  }

  /// `name` with its extension replaced (or added): «IMG_1234.HEIC» → «IMG_1234.jpg».
  static String withExtension(String name, String ext) {
    final dot = name.lastIndexOf('.');
    return '${dot > 0 ? name.substring(0, dot) : name}.$ext';
  }

  /// A rough page count for the list («3 ص»); the API counts pages exactly when it reads the file.
  static int pdfPages(Uint8List bytes) {
    final text = latin1.decode(bytes, allowInvalid: true);
    final count = RegExp(r'/Type\s*/Page[^s]').allMatches(text).length;
    return max(count, 1);
  }
}
