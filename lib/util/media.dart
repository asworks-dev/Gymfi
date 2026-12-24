// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

/// True in a browser build, where media is kept in local storage.
const bool isWebBuild = bool.fromEnvironment('dart.library.js_interop');

/// True when an exercise demo points at a video rather than an image.
///
/// A demo is either a `data:video/...` URL, a remote link, or a file the user
/// picked from the device. Only the video kinds are played; everything else is
/// shown as a picture.
bool isVideoDemo(String demo) {
  final String lower = demo.toLowerCase();
  if (lower.startsWith('data:video/')) return true;
  if (lower.startsWith('data:image/')) return false;
  final int query = lower.indexOf('?');
  final String path = query < 0 ? lower : lower.substring(0, query);
  return <String>['.mp4', '.mov', '.m4v', '.webm', '.ogv', '.avi', '.mkv']
      .any(path.endsWith);
}
