// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/models/app_backup.dart';
import 'package:gymfi_flutter/models/day_summary.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/services/key_vault.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  return AppState.bootstrap(vault: MemoryKeyVault());
}

FoodEntry _entry({
  required String id,
  required String name,
  required int calories,
  required int protein,
  required DateTime at,
}) => FoodEntry(
  id: id,
  name: name,
  calories: calories.toDouble(),
  protein: protein.toDouble(),
  carbs: 0,
  fats: 0,
  sodium: 0,
  amount: 100,
  amountType: 'grams',
  timestamp: at.millisecondsSinceEpoch,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('day close writes each past day once, including an empty day', () async {
    final AppState state = await _state();
    state.logs = <FoodEntry>[
      _entry(
        id: 'l1',
        name: 'Rice',
        calories: 350,
        protein: 8,
        at: DateTime(2026, 12, 10, 12),
      ),
      _entry(
        id: 'l2',
        name: 'Eggs',
        calories: 140,
        protein: 12,
        at: DateTime(2026, 12, 12, 9),
      ),
      _entry(
        id: 'l3',
        name: 'Toast',
        calories: 90,
        protein: 3,
        at: DateTime(2026, 12, 12, 9, 5),
      ),
    ];

    final int added = await state.closePastDays(
      now: DateTime(2026, 12, 13, 0, 5),
      from: '2026-12-10',
    );

    expect(added, 3);
    expect(state.daySummaries.length, 3);
    expect(state.daySummaries.first.date, '2026-12-12');
    expect(state.daySummaries.last.date, '2026-12-10');

    final DaySummary tenth = state.summaryForDateKey('2026-12-10')!;
    expect(tenth.calories, 350);
    expect(tenth.protein, 8);
    expect(tenth.meals.length, 1);
    expect(tenth.meals.single.name, 'Rice');

    final DaySummary eleventh = state.summaryForDateKey('2026-12-11')!;
    expect(eleventh.isEmpty, isTrue);
    expect(eleventh.calories, 0);
    expect(eleventh.meals, isEmpty);

    final DaySummary twelfth = state.summaryForDateKey('2026-12-12')!;
    expect(twelfth.calories, 230);
    expect(twelfth.protein, 15);
    expect(twelfth.meals.length, 2);

    final int again = await state.closePastDays(
      now: DateTime(2026, 12, 13, 0, 10),
      from: '2026-12-10',
    );
    expect(again, 0);
    expect(state.daySummaries.length, 3);

    await state.persistNow();
    final AppState reloaded = await AppState.bootstrap(
      vault: MemoryKeyVault(),
    );
    expect(reloaded.daySummaries.length, 3);
    expect(reloaded.summaryForDateKey('2026-12-12')!.calories, 230);
    expect(reloaded.summaryForDateKey('2026-12-11')!.isEmpty, isTrue);
  });

  test('backup keeps day summaries and their foods', () async {
    final AppState state = await _state();
    state.logs = <FoodEntry>[
      _entry(
        id: 'l1',
        name: 'Rice',
        calories: 350,
        protein: 8,
        at: DateTime(2026, 12, 12, 12),
      ),
    ];
    await state.closePastDays(
      now: DateTime(2026, 12, 13, 0, 5),
      from: '2026-12-12',
    );
    final AppBackup backup = await state.buildBackup();
    final AppBackup restored = AppBackup.fromJson(backup.toJson());

    expect(restored.daySummaries.length, 1);
    expect(restored.daySummaries.single.date, '2026-12-12');
    expect(restored.daySummaries.single.calories, 350);
    expect(restored.daySummaries.single.meals.single.name, 'Rice');
    expect(restored.dayCloseAnchor, isNotEmpty);
  });
}
