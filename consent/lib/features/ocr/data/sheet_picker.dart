import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:image_picker/image_picker.dart';

import 'temp_files_web.dart' if (dart.library.io) 'temp_files_io.dart';

/// Where the examination-sheet photo comes from.
enum SheetSource { camera, gallery, file }

/// Picks the sheet and hands back its bytes in memory. Overridden in tests.
abstract interface class SheetPicker {
  /// The sources this device offers, in the order shown.
  List<SheetSource> get sources;

  Future<Uint8List?> pick(SheetSource source);
}

/// The device's camera and gallery on Android and iOS (image_picker, as the DentLegal app uses it), the file chooser
/// on the web and desktop (file_picker; a phone browser offers its camera there itself). The bytes are read into
/// memory and the picker's temporary copy is deleted at once: nothing of the sheet stays on disk.
class DeviceSheetPicker implements SheetPicker {
  const DeviceSheetPicker();

  static bool get _mobile => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  @override
  List<SheetSource> get sources => _mobile ? const [SheetSource.camera, SheetSource.gallery] : const [SheetSource.file];

  @override
  Future<Uint8List?> pick(SheetSource source) => switch (source) {
    SheetSource.camera => _image(ImageSource.camera),
    SheetSource.gallery => _image(ImageSource.gallery),
    SheetSource.file => _file(),
  };

  Future<Uint8List?> _image(ImageSource source) async {
    // A quality and size make iOS hand over a JPEG (not HEIC) and keep the copy small; no location metadata.
    final shot = await ImagePicker().pickImage(source: source, imageQuality: 95, maxWidth: 3200, maxHeight: 3200, requestFullMetadata: false);
    if (shot == null) return null;
    try {
      return await shot.readAsBytes();
    } finally {
      await deleteTempFile(shot.path);
    }
  }

  Future<Uint8List?> _file() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp']);
    if (file == null) return null;
    // The user's own file on desktop, or a browser blob: read it, never delete it.
    return file.readAsBytes();
  }
}
