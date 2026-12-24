// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

// Platform-specific photo persistence.
//
// Mobile/desktop store JPEG files in the app support directory; web has no
// durable file system, so it keeps base64 data URLs. Both expose the same API.
export 'photo_store_io.dart' if (dart.library.js_interop) 'photo_store_web.dart';
