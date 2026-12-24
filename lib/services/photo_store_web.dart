// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// Web photo store: local storage is the only durable option in a browser, so
/// photos are kept as base64 data URLs (the same representation the web app
/// and the backup format already use).
class PhotoStore {
  const PhotoStore();

  Future<String> store(Uint8List bytes, String extension) async =>
      'data:image/jpeg;base64,${base64Encode(bytes)}';

  /// A demo clip for a custom exercise. The browser keeps media as data URLs,
  /// so the type has to say video or the player will not open it.
  Future<String> storeVideo(Uint8List bytes, String extension) async {
    final String type = switch (extension) {
      'mov' => 'video/quicktime',
      'webm' => 'video/webm',
      'm4v' => 'video/x-m4v',
      _ => 'video/mp4',
    };
    return 'data:$type;base64,${base64Encode(bytes)}';
  }

  Future<String> toDataUrl(String ref) async => ref;

  Future<String> fromDataUrl(String dataUrl) async => dataUrl;

  ImageProvider image(String ref) {
    if (!ref.startsWith('data:')) {
      return NetworkImage(ref);
    }
    final int comma = ref.indexOf(',');
    if (comma < 0) {
      return NetworkImage(ref);
    }
    return MemoryImage(base64Decode(ref.substring(comma + 1)));
  }

  Future<void> delete(String ref) async {}
}
