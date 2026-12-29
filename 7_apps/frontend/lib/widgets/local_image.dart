// Picks the right file code per platform: real files on phones,
// nothing on the web (the browser has no file paths).
export 'local_image_stub.dart' if (dart.library.io) 'local_image_io.dart';
