// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/services/local_mirror_io.dart';
import 'package:gymfi_flutter/services/storage_service.dart';

void main() {
  test('the folder mirror writes, reads, lists and clears real files',
      () async {
    final Directory folder =
        await Directory.systemTemp.createTemp('gymfi-mirror-');
    addTearDown(() async {
      if (await folder.exists()) await folder.delete(recursive: true);
    });
    final IoLocalMirror mirror = IoLocalMirror(folder: folder);

    expect(
      await mirror.write(StorageService.kLogs, '[{"name":"Egg"}]'),
      isTrue,
    );
    expect(await mirror.read(StorageService.kLogs), contains('Egg'));

    final Map<String, String> values = await mirror.readAll();
    expect(values[StorageService.kLogs], contains('Egg'));

    // A second write replaces the first without leaving a temp file.
    await mirror.write(StorageService.kLogs, '[{"name":"Toast"}]');
    expect(await mirror.read(StorageService.kLogs), contains('Toast'));
    final List<String> names = await folder
        .list()
        .map((FileSystemEntity entity) => entity.uri.pathSegments.last)
        .toList();
    expect(names.where((String name) => name.endsWith('.tmp')), isEmpty);

    await mirror.clear();
    expect(await folder.exists(), isFalse);
  });
}
