// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'local_mirror_base.dart';
import 'local_mirror_stub.dart'
    if (dart.library.io) 'local_mirror_io.dart' as platform;

export 'local_mirror_base.dart';

/// Picks the file mirror on Android, iOS, Windows, macOS and Linux, and the
/// no-op mirror on web. The conditional import keeps `dart:io` out of web.
LocalMirror createLocalMirror() => platform.createLocalMirror();
