import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';

import '../../cases/data/api_mappers.dart';
import '../../cases/domain/case_models.dart';
import '../domain/document_picker.dart';

/// Real files from the device: a PDF from Files, or a photo taken with the camera (the scanner source uses the camera
/// too until the native document scanner is added, plan §6.5). Size and type limits match the API (20 MB; PDF, JPEG, PNG).
///
/// The file is read into memory (at most 20 MB) and uploaded from there: a browser gives no file path, so the dentist
/// web app and the phone app share one upload path. On the web the photo source opens the file chooser (images only).
class DeviceDocumentPicker implements DocumentPicker {
  static const maxBytes = 20 * 1024 * 1024;

  @override
  Future<CaseDocument?> pick(PickSource source) async {
    final file = switch (source) {
      PickSource.pdf => await _pdf(),
      PickSource.photo || PickSource.scanner => await _photo(),
    };
    if (file == null) return null;
    final (name, bytes) = file;
    if (bytes.length > maxBytes) throw const DocumentTooLarge();
    final lower = name.toLowerCase();
    final isPdf = lower.endsWith('.pdf');
    return CaseDocument(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 20)}',
      ref: '',
      name: name,
      kind: DocumentKind.other,
      pages: isPdf ? pdfPages(bytes) : 1,
      sizeLabel: ApiMappers.sizeLabel(bytes.length),
      isImage: !isPdf,
      bytes: bytes,
      mime: isPdf ? 'application/pdf' : (lower.endsWith('.png') ? 'image/png' : 'image/jpeg'),
    );
  }

  Future<(String, Uint8List)?> _pdf() async {
    final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf']);
    if (files.isEmpty) return null;
    final f = files.first;
    return (f.name, await f.readAsBytes());
  }

  Future<(String, Uint8List)?> _photo() async {
    final shot = await ImagePicker().pickImage(source: kIsWeb ? ImageSource.gallery : ImageSource.camera, imageQuality: 85, maxWidth: 2400);
    if (shot == null) return null;
    final name = shot.name.isEmpty ? 'photo-${DateTime.now().millisecondsSinceEpoch}.jpg' : shot.name;
    return (name, await shot.readAsBytes());
  }

  /// A rough page count for the list («3 ص»); the API counts pages exactly when it reads the file.
  static int pdfPages(Uint8List bytes) {
    final text = latin1.decode(bytes, allowInvalid: true);
    final count = RegExp(r'/Type\s*/Page[^s]').allMatches(text).length;
    return max(count, 1);
  }
}

class DocumentTooLarge implements Exception {
  const DocumentTooLarge();

  @override
  String toString() => 'حجم الملف أكبر من 20 م.ب.';
}
