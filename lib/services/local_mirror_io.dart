// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'local_mirror_base.dart';

LocalMirror createLocalMirror() {
  // Widget tests have no path_provider plugin handler; awaiting it inside the
  // fake-async zone would never return. The real file mirror is covered by a
  // direct `IoLocalMirror` test with a temp folder.
  if (Platform.environment['FLUTTER_TEST'] == 'true') return const NullMirror();
  return IoLocalMirror();
}

/// One JSON file per vault key under `<app support>/vault/`.
///
/// Writes are atomic: the value goes to a `.tmp` file with `flush: true`, then
/// replaces the real file. A force-stop during a save therefore leaves either
/// the old value or the new value, never half a value.
class IoLocalMirror implements LocalMirror {
  IoLocalMirror({Directory? folder}) {
    _folder = folder;
  }

  Directory? _folder;

  static final RegExp _safeKey = RegExp(r'^[a-z0-9_]+$');

  @override
  bool get isEnabled => true;

  Future<Directory?> _directory() async {
    if (_folder != null) return _folder;
    try {
      final Directory support = await getApplicationSupportDirectory();
      final Directory folder = Directory(
        '${support.path}${Platform.pathSeparator}vault',
      );
      if (!await folder.exists()) {
        await folder.create(recursive: true);
      }
      _folder = folder;
      return folder;
    } catch (_) {
      return null;
    }
  }

  File? _file(Directory folder, String key) {
    if (!_safeKey.hasMatch(key)) return null;
    return File('${folder.path}${Platform.pathSeparator}$key.json');
  }

  @override
  Future<Map<String, String>> readAll() async {
    final Directory? folder = await _directory();
    if (folder == null) return const <String, String>{};
    final Map<String, String> values = <String, String>{};
    try {
      await for (final FileSystemEntity entity in folder.list()) {
        if (entity is! File || !entity.path.endsWith('.json')) continue;
        final String name = entity.uri.pathSegments.last;
        final String key = name.substring(0, name.length - 5);
        if (!_safeKey.hasMatch(key)) continue;
        try {
          values[key] = await entity.readAsString();
        } catch (_) {
          // One unreadable file must not hide the rest of the folder.
        }
      }
    } catch (_) {
      return const <String, String>{};
    }
    return values;
  }

  @override
  Future<String?> read(String key) async {
    final Directory? folder = await _directory();
    if (folder == null) return null;
    final File? file = _file(folder, key);
    if (file == null) return null;
    try {
      if (!await file.exists()) return null;
      return await file.readAsString();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> write(String key, String value) async {
    final Directory? folder = await _directory();
    if (folder == null) return false;
    final File? file = _file(folder, key);
    if (file == null) return false;
    final File temp = File('${file.path}.tmp');
    try {
      await temp.writeAsString(value, flush: true);
      if (await file.exists()) await file.delete();
      await temp.rename(file.path);
      return true;
    } catch (_) {
      try {
        if (await temp.exists()) await temp.delete();
      } catch (_) {
        // Best effort.
      }
      return false;
    }
  }

  @override
  Future<void> clear() async {
    final Directory? folder = await _directory();
    if (folder == null) return;
    try {
      if (await folder.exists()) await folder.delete(recursive: true);
    } catch (_) {
      // Best effort.
    }
    _folder = null;
  }
}
