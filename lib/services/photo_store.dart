// Platform-specific photo persistence.
//
// Mobile/desktop store JPEG files in the app support directory; web has no
// durable file system, so it keeps base64 data URLs. Both expose the same API.
export 'photo_store_io.dart' if (dart.library.js_interop) 'photo_store_web.dart';
