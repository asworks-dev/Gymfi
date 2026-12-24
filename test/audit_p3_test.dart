// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/user_settings.dart';
import 'package:gymfi_flutter/models/weight_entry.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/util/report_data.dart';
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

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(430, 932);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  test('CSV cells that start a formula are prefixed', () {
    const WorkoutLog log = WorkoutLog(
      id: 'l1',
      date: '2026-12-02',
      dayId: 'd1',
      dayTitle: 'Push Day',
      exercises: <Exercise>[
        Exercise(
          id: 'e1',
          name: '=1+1',
          sets: 1,
          reps: '5',
          weight: 10,
          unit: 'kg',
          performedSets: <PerformedSet>[
            PerformedSet(weight: 10, reps: 5),
          ],
        ),
      ],
    );
    final ReportData data = ReportData.build(
      kind: ReportKind.full,
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 10),
      workoutLogs: const <WorkoutLog>[log],
      foodLogs: const <FoodEntry>[],
      weights: const <WeightEntry>[],
      settings: const UserSettings(),
    );
    expect(data.csv(), contains("'=1+1"));
  });

  testWidgets('the app follows the OS text scale', (WidgetTester tester) async {
    _phone(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final AppState state = await _state();

    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('CURRENT PROGRESS'), findsOneWidget);
  });

  testWidgets('header actions meet the touch target', (WidgetTester tester) async {
    _phone(tester);
    final AppState state = await _state();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump();

    final Size settings = tester.getSize(find.byTooltip('Settings'));
    expect(settings.width, greaterThanOrEqualTo(44));
    expect(settings.height, greaterThanOrEqualTo(44));
  });

  testWidgets('deleting a meal asks first', (WidgetTester tester) async {
    _phone(tester);
    final AppState state = await _state();
    state.addLog(
      const FoodDraft(
        name: 'Oats',
        amount: 100,
        amountType: 'grams',
        calories: 300,
        protein: 10,
        carbs: 50,
        fats: 5,
        sodium: 0,
      ),
    );
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump();

    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pump();
    expect(find.text('Delete Oats?'), findsOneWidget);
    expect(state.logs, hasLength(1));

    await tester.tap(find.text('DELETE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(state.logs, isEmpty);
  });
}
