import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;

import '../domain/image_prep.dart';

/// The image work of the capture step, off the UI thread: `compute` runs it in a background isolate on Android, iOS
/// and desktop (on the web it runs in place, on the copy already reduced to 2,400 px). Overridden in widget tests,
/// where isolates don't run under the fake clock.
class SheetImageProcessor {
  const SheetImageProcessor();

  /// The picked file → the working copy (orientation applied, EXIF dropped, long edge ≤ 2,400 px).
  Future<SheetImage> working(Uint8List source) => compute(prepareWorkingImage, source);

  /// The working copy → the file to upload (turned, cropped, enhanced if asked, JPEG ~85, ≤ 10 MB).
  Future<SheetImage> forUpload(Uint8List working, SheetEdit edit) => compute(renderForUpload, (working, edit));

  /// A small enhanced copy for the crop screen.
  Future<SheetImage> enhancedPreview(Uint8List working) => compute(enhancedPreviewOf, working);
}

/// The same work on the calling thread, for tests.
class InlineSheetImageProcessor implements SheetImageProcessor {
  const InlineSheetImageProcessor();

  @override
  Future<SheetImage> working(Uint8List source) async => prepareWorkingImage(source);

  @override
  Future<SheetImage> forUpload(Uint8List working, SheetEdit edit) async => renderForUpload((working, edit));

  @override
  Future<SheetImage> enhancedPreview(Uint8List working) async => enhancedPreviewOf(working);
}
