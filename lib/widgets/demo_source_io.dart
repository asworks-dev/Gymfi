// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:io';

import 'package:video_player/video_player.dart';

/// Files on device play from disk; links and data URLs stream.
VideoPlayerController demoVideoController(String src) {
  final Uri? uri = Uri.tryParse(src);
  if (uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https' || uri.scheme == 'data')) {
    return VideoPlayerController.networkUrl(uri);
  }
  return VideoPlayerController.file(File(src));
}
