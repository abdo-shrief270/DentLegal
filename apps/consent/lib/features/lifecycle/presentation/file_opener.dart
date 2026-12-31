import 'dart:typed_data';

import 'file_opener_web.dart' if (dart.library.io) 'file_opener_io.dart' as platform;

/// Hands a downloaded record file to the user: on the web it opens in a new tab (the browser's PDF viewer, with its
/// own download button); on a phone or tablet the bytes go to a temporary file and the system share sheet, from which
/// the file can be opened, saved or sent. Nothing is kept by the app.
abstract interface class FileOpener {
  /// [url] is the signed link (on the web it is opened directly when it is not a `data:` link); [bytes] fetches the
  /// file when the platform needs the bytes.
  Future<void> open({required String url, required Future<Uint8List> Function() bytes, required String fileName, required String mimeType});
}

class PlatformFileOpener implements FileOpener {
  const PlatformFileOpener();

  @override
  Future<void> open({required String url, required Future<Uint8List> Function() bytes, required String fileName, required String mimeType}) =>
      platform.openFile(url: url, bytes: bytes, fileName: fileName, mimeType: mimeType);
}
