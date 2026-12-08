// Platform split: dart:io elsewhere, a stub on the web with no writable dir.
export 'image_store_stub.dart' if (dart.library.io) 'image_store_io.dart';
