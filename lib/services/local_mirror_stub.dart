// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'local_mirror_base.dart';

/// Web has no app-support folder. The preference store stays the only copy.
LocalMirror createLocalMirror() => const NullMirror();
