import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// A device: the bytes go to the share sheet (share_plus writes them to a temporary file), from which the user opens
/// the PDF in a viewer, saves it to Files or sends it.
Future<void> openFile({required String url, required Future<Uint8List> Function() bytes, required String fileName, required String mimeType}) async {
  final data = await bytes();
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(data, mimeType: mimeType, name: fileName)],
      fileNameOverrides: [fileName],
    ),
  );
}
