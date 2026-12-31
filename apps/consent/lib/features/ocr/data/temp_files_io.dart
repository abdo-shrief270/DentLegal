import 'dart:io';

/// Deletes a temporary file the image picker wrote (the camera shot or the gallery copy in the app's cache).
Future<void> deleteTempFile(String path) async {
  if (path.isEmpty) return;
  try {
    final file = File(path);
    if (await file.exists()) await file.delete();
  } on Object {
    // Already gone, or the cache was cleared: nothing to do.
  }
}
