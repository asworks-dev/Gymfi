// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/services/local_mirror_base.dart';
import 'package:gymfi_flutter/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryMirror implements LocalMirror {
  _MemoryMirror([Map<String, String>? initial])
    : values = <String, String>{...?initial};

  final Map<String, String> values;

  @override
  bool get isEnabled => true;

  @override
  Future<Map<String, String>> readAll() async => Map<String, String>.of(values);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<bool> write(String key, String value) async {
    values[key] = value;
    return true;
  }

  @override
  Future<void> clear() async {
    values.clear();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
  });

  test('every written key also lands in the folder mirror', () async {
    final _MemoryMirror mirror = _MemoryMirror();
    final StorageService storage = StorageService(prefs, mirror: mirror);

    final bool saved = await storage.writeAll(<String, String>{
      StorageService.kLogs: '[{"name":"Egg"}]',
      StorageService.kSettings: '{"name":"Ardit"}',
    });

    expect(saved, isTrue);
    expect(mirror.values[StorageService.kLogs], contains('Egg'));
    expect(mirror.values[StorageService.kSettings], contains('Ardit'));
  });

  test('a corrupt cache falls back to the folder copy', () async {
    await prefs.setString(StorageService.kLogs, 'not json');
    final _MemoryMirror mirror = _MemoryMirror(<String, String>{
      StorageService.kLogs: '[{"name":"Egg"}]',
    });
    final StorageService storage = StorageService(
      prefs,
      mirror: mirror,
      mirrorValues: mirror.values,
    );

    expect(storage.read(StorageService.kLogs), contains('Egg'));
  });

  test('a missing cache value falls back to the folder copy', () async {
    final _MemoryMirror mirror = _MemoryMirror(<String, String>{
      StorageService.kSettings: '{"name":"Ardit"}',
    });
    final StorageService storage = StorageService(
      prefs,
      mirror: mirror,
      mirrorValues: mirror.values,
    );

    expect(storage.read(StorageService.kSettings), contains('Ardit'));
  });

  test('a plain theme value is not rejected by the JSON check', () async {
    await prefs.setString(StorageService.kTheme, 'dark');
    final StorageService storage = StorageService(prefs);

    expect(storage.read(StorageService.kTheme), 'dark');
  });

  test('clear removes the folder copy too', () async {
    final _MemoryMirror mirror = _MemoryMirror(<String, String>{
      StorageService.kLogs: '[]',
    });
    final StorageService storage = StorageService(prefs, mirror: mirror);

    await storage.clear();

    expect(mirror.values, isEmpty);
  });
}
