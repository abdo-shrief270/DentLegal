import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// The web: a signed link opens in a new tab as it is. A `data:` link (fake mode) can't be opened at the top level,
/// so its bytes become a blob URL first, decoded here without waiting, so the browser still sees the user's tap and
/// doesn't block the new tab.
Future<void> openFile({required String url, required Future<Uint8List> Function() bytes, required String fileName, required String mimeType}) async {
  if (!url.startsWith('data:')) {
    web.window.open(url, '_blank');
    return;
  }
  final data = UriData.parse(url).contentAsBytes();
  final blob = web.Blob([data.toJS].toJS, web.BlobPropertyBag(type: mimeType));
  web.window.open(web.URL.createObjectURL(blob), '_blank');
}
