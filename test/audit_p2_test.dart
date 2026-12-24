// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/ai/ai_prompt.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/models/catalog_exercise.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/user_settings.dart';
import 'package:gymfi_flutter/models/weight_entry.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/services/storage_service.dart';
import 'package:gymfi_flutter/sheets/log_lift_sheet.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/theme/app_theme.dart';
import 'package:gymfi_flutter/util/dates.dart';
import 'package:gymfi_flutter/util/report_data.dart';
import 'package:gymfi_flutter/util/training_stats.dart';
import 'package:gymfi_flutter/widgets/common.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppState state = await AppState.bootstrap();
  state.saveSettings(
    state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
  );
  return state;
}

Widget _host(AppState state, Widget child) => AppScope(
      state: state,
      child: MaterialApp(
        theme: buildAppTheme(AppColors.light),
        home: Scaffold(body: child),
      ),
    );

void main() {
  test('a legacy pound weigh-in is kilograms everywhere', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      StorageService.kWeightEntries: jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'w1',
          'date': '2026-12-01',
          'weight': 176.37,
          'unit': 'lbs',
        },
      ]),
    });
    final AppState state = await AppState.bootstrap();

    expect(state.latestWeightKg, closeTo(80, 0.01));
    expect(state.settings.weightKg, closeTo(80, 0.01));
    final String prompt = buildAiSystemPrompt(state);
    expect(prompt, contains('Current weight: 80.0 kg'));
    expect(prompt, isNot(contains('Current weight: 176.4 kg')));
  });

  test('reports state their denominators and record range', () async {
    final FoodEntry meal = FoodEntry(
      id: 'f1',
      name: 'Oats',
      calories: 500,
      protein: 30,
      carbs: 50,
      fats: 10,
      sodium: 0,
      amount: 100,
      amountType: 'grams',
      timestamp: DateTime(2026, 12, 2).millisecondsSinceEpoch,
    );
    const WorkoutLog log = WorkoutLog(
      id: 'l1',
      date: '2026-12-02',
      dayId: 'd1',
      dayTitle: 'Push Day',
      exercises: <Exercise>[
        Exercise(
          id: 'e1',
          name: 'Bench Press',
          sets: 1,
          reps: '5',
          weight: 100,
          unit: 'kg',
          performedSets: <PerformedSet>[
            PerformedSet(weight: 100, reps: 5),
          ],
        ),
      ],
    );
    final ReportData data = ReportData.build(
      kind: ReportKind.full,
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 10),
      workoutLogs: const <WorkoutLog>[log],
      foodLogs: <FoodEntry>[meal],
      weights: const <WeightEntry>[],
      settings: const UserSettings(),
    );

    expect(data.averageKcal, 500);
    expect(data.markdown(), contains('Average on logged days'));
    expect(data.markdown(), contains('## Best ever (all history)'));
    expect(data.csv(), contains('Average kcal / logged day'));
    expect(data.csv(), contains('# Best ever (all history)'));
    expect(
      data.highlights.any(
        ((String, String) row) => row.$1 == 'Avg intake / logged day',
      ),
      isTrue,
    );
  });

  test('timed sets add no fake volume while actual reps win', () {
    const Exercise timed = Exercise(
      id: 't1',
      name: 'Plank',
      sets: 3,
      reps: '60',
      weight: 20,
      unit: 'kg',
      mode: 'time',
    );
    expect(volumeKgOf(timed), 0);

    const Exercise ranged = Exercise(
      id: 'r1',
      name: 'Bench Press',
      sets: 3,
      reps: '8-12',
      weight: 100,
      unit: 'kg',
      performedSets: <PerformedSet>[PerformedSet(weight: 100, reps: 12)],
    );
    expect(volumeKgOf(ranged), 1200);
  });

  testWidgets('a PR accepts more than ten reps and keeps its date',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();

    await tester.pumpWidget(
      _host(
        state,
        const LogLiftSheet(
          exercise: CatalogExercise(
            id: 'bench',
            name: 'Bench Press',
            primary: 'chest',
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('log-lift-weight')),
        matching: find.byType(TextField),
      ),
      '100',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('log-lift-reps')),
        matching: find.byType(TextField),
      ),
      '1000',
    );
    await tester.pump();
    expect(
      tester
          .widget<PrimaryButton>(
            find.byKey(const ValueKey<String>('log-lift-save')),
          )
          .onPressed,
      isNull,
    );

    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('log-lift-reps')),
        matching: find.byType(TextField),
      ),
      '11',
    );
    await tester.pump();
    expect(
      tester
          .widget<PrimaryButton>(
            find.byKey(const ValueKey<String>('log-lift-save')),
          )
          .onPressed,
      isNotNull,
    );

    final DateTime now = DateTime.now();
    DateTime expected = DateTime(now.year, now.month, now.day);
    if (now.day > 1) {
      await tester.tap(find.byKey(const ValueKey<String>('log-lift-date')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('${now.day - 1}').last);
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expected = DateTime(now.year, now.month, now.day - 1);
    }

    await tester.tap(find.byKey(const ValueKey<String>('log-lift-save')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(state.manualLifts.single.date, dateKeyOf(expected));
    expect(state.manualLifts.single.reps, 11);
  });
}
