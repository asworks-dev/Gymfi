// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/services/local_mirror_io.dart';
import 'package:gymfi_flutter/services/storage_service.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/manual_lift.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

FoodDraft _draft(String name) => FoodDraft(
  name: name,
  amount: 100,
  amountType: 'grams',
  calories: 100,
  protein: 10,
  carbs: 5,
  fats: 2,
  sodium: 20,
);

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  return AppState.bootstrap();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a rapid burst reaches the real folder mirror', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Directory folder = await Directory.systemTemp.createTemp(
      'gymfi-save-',
    );
    addTearDown(() => folder.delete(recursive: true));
    final IoLocalMirror mirror = IoLocalMirror(folder: folder);
    final AppState state = AppState(StorageService(prefs, mirror: mirror));
    await state.load();

    for (int i = 0; i < 10; i++) {
      state.addLog(_draft('Meal $i'));
    }
    await state.pendingSave;
    final int micros = state.lastSaveMicros;
    final String? onDisk = await mirror.read(StorageService.kLogs);
    final List<dynamic> saved = jsonDecode(onDisk!) as List<dynamic>;

    // ignore: avoid_print
    print('DISK_MS burst10=${micros / 1000}');
    expect(saved, hasLength(10));
    expect(onDisk, contains('Meal 9'));
    expect(micros, greaterThan(0));
    expect(micros, lessThan(3000000));
  });

  test('a meal, a set and a weight each save quickly', () async {
    final AppState state = await _state();

    state.addLog(_draft('Egg'));
    await state.pendingSave;
    final int meal = state.lastSaveMicros;

    state.addWeight(80, 'kg');
    await state.pendingSave;
    final int weight = state.lastSaveMicros;

    state.addManualLift(
      const ManualLift(
        id: 'seed',
        date: '2026-12-13',
        exerciseName: 'Barbell Bench Press',
        muscleId: 'chest',
        liftId: 'bench_press',
        weightKg: 100,
        reps: 5,
      ),
    );
    await state.pendingSave;
    final int lift = state.lastSaveMicros;

    // ignore: avoid_print
    print(
      'SAVE_MS meal=${meal / 1000} weight=${weight / 1000} lift=${lift / 1000}',
    );
    expect(meal, greaterThan(0));
    expect(weight, greaterThan(0));
    expect(lift, greaterThan(0));
    expect(meal, lessThan(2000000));
    expect(weight, lessThan(2000000));
    expect(lift, lessThan(2000000));
  });
}
