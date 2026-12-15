import 'local_mirror_base.dart';

/// Web has no app-support folder. The preference store stays the only copy.
LocalMirror createLocalMirror() => const NullMirror();
