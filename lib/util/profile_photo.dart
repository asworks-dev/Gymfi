// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';
import 'dart:typed_data';

/// The profile photo is stored inline on `UserSettings.photo` as a JPEG data
/// URL. That keeps it inside the settings JSON, so it survives a restart and
/// travels with a backup without a second storage key.
String encodeProfilePhoto(Uint8List bytes) =>
    'data:image/jpeg;base64,${base64Encode(bytes)}';

/// Returns null for an empty or malformed value so callers can fall back to the
/// placeholder avatar instead of throwing inside a build.
Uint8List? decodeProfilePhoto(String value) {
  final int comma = value.indexOf(',');
  if (!value.startsWith('data:image/') || comma < 0) return null;
  try {
    final Uint8List bytes = base64Decode(value.substring(comma + 1));
    return bytes.isEmpty ? null : bytes;
  } catch (_) {
    return null;
  }
}
