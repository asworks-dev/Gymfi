// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/models/ai_chat.dart';
import 'package:gymfi_flutter/models/app_backup.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/food_result.dart';
import 'package:gymfi_flutter/models/goal_phase.dart';
import 'package:gymfi_flutter/models/manual_lift.dart';
import 'package:gymfi_flutter/models/routine.dart';
import 'package:gymfi_flutter/models/user_settings.dart';
import 'package:gymfi_flutter/models/weight_entry.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/screens/data_screen.dart';
import 'package:gymfi_flutter/services/backup_service.dart';
import 'package:gymfi_flutter/services/food_service.dart';
import 'package:gymfi_flutter/sheets/edit_log_sheet.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/strength/profile_adapter.dart';
import 'package:gymfi_flutter/strength/ranking.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/theme/app_theme.dart';
import 'package:gymfi_flutter/util/dates.dart';
import 'package:gymfi_flutter/util/goal_phases.dart';
import 'package:gymfi_flutter/util/training_stats.dart';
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

FoodDraft _draft(String name) => FoodDraft(
      name: name,
      amount: 100,
      amountType: 'grams',
      calories: 100,
      protein: 10,
      carbs: 10,
      fats: 1,
      sodium: 0,
    );

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(430, 932);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _host(AppState state, Widget child) => AppScope(
      state: state,
      child: MaterialApp(
        theme: buildAppTheme(AppColors.light),
        home: child,
      ),
    );

const Exercise _bench = Exercise(
  id: 'bench',
  name: 'Barbell Bench Press',
  sets: 3,
  reps: '10',
  weight: 60,
  unit: 'kg',
);

void main() {
  test('a restore can be undone', () async {
    final AppState state = await _state();
    state.addLog(_draft('First'));
    final AppBackup before = await state.buildBackup();
    state.addLog(_draft('Second'));
    expect(state.logs, hasLength(2));

    expect(await state.restore(before), isTrue);
    expect(state.logs.map((FoodEntry e) => e.name), <String>['First']);
    expect(state.hasPreRestore, isTrue);

    expect(await state.undoRestore(), isTrue);
    expect(
      state.logs.map((FoodEntry e) => e.name).toSet(),
      <String>{'First', 'Second'},
    );
    expect(state.hasPreRestore, isFalse);
  });

  test('AI chats survive a backup', () async {
    final AppState state = await _state();
    final AiChat chat = state.startAiChat();
    state.addAiChatMessage(
      chat.id,
      AiChatMessage(
        id: 'm1',
        role: 'user',
        text: 'How is my bench?',
        timestamp: DateTime.now().millisecondsSinceEpoch,
      ),
    );

    final AppBackup backup = await state.buildBackup();
    expect(backup.aiChats, hasLength(1));
    final AppBackup decoded = const BackupService().decode(
      const BackupService().encode(backup),
    );
    final AppState second = await _state();
    expect(await second.restore(decoded), isTrue);
    expect(second.aiChats.single.messages.single.text, 'How is my bench?');
  });

  testWidgets('data shows the last backup age', (WidgetTester tester) async {
    _phone(tester);
    final AppState state = await _state();
    state.lastBackupDate = dateKeyOf(
      DateTime.now().subtract(const Duration(days: 20)),
    );

    await tester.pumpWidget(_host(state, const DataScreen()));
    await tester.pump();

    expect(find.textContaining('20 days ago'), findsOneWidget);
    expect(find.textContaining('time to back up again'), findsOneWidget);
  });

  testWidgets('home shows the current bodyweight', (WidgetTester tester) async {
    _phone(tester);
    final AppState state = await _state();
    state.addWeight(80, 'kg');

    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump();

    expect(find.text('BODYWEIGHT'), findsOneWidget);
    expect(find.text('80 KG'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
  });

  test('weights before the first phase stay in a phase', () {
    const List<WeightEntry> weights = <WeightEntry>[
      WeightEntry(id: 'w1', date: '2026-01-05', weight: 80, unit: 'kg'),
      WeightEntry(id: 'w2', date: '2026-02-05', weight: 79, unit: 'kg'),
      WeightEntry(id: 'w3', date: '2026-06-10', weight: 77, unit: 'kg'),
    ];
    const List<GoalPhase> phases = <GoalPhase>[
      GoalPhase(id: 'p1', goal: 'lose', startDate: '2026-06-01'),
    ];

    final List<GoalPhaseSpan> spans = goalPhaseSpans(weights, phases);
    expect(spans.single.weights, hasLength(3));
    expect(spans.single.weights.first.date, '2026-01-05');
  });

  test('a session can be logged for a past date', () async {
    final AppState state = await _state();
    final WorkoutDay day = WorkoutDay(
      id: 'd1',
      title: 'Push Day',
      exercises: const <Exercise>[_bench],
    );
    state.setSplit(
      WorkoutSplit(
        name: 'Test',
        isConfigured: true,
        days: <WorkoutDay>[day],
      ),
    );
    state.updateDraftSet(day, _bench, 0, weight: 60, reps: 10, done: true);

    final WorkoutLog? log = state.completeWorkout(
      day,
      date: DateTime(2026, 1, 15),
    );
    expect(log, isNotNull);
    expect(log!.date, '2026-01-15');
    expect(state.workoutLogs.single.date, '2026-01-15');
  });

  test('a future date is clamped to today', () async {
    final AppState state = await _state();
    final WorkoutDay day = WorkoutDay(
      id: 'd1',
      title: 'Push Day',
      exercises: const <Exercise>[_bench],
    );
    state.setSplit(
      WorkoutSplit(
        name: 'Test',
        isConfigured: true,
        days: <WorkoutDay>[day],
      ),
    );
    state.updateDraftSet(day, _bench, 0, weight: 60, reps: 10, done: true);

    final WorkoutLog? log = state.completeWorkout(
      day,
      date: DateTime(2030, 1, 1),
    );
    expect(log, isNotNull);
    expect(log!.date, dateKeyOf(DateTime.now()));
  });

  test('a cleared routine stays cleared', () async {
    final AppState state = await _state();
    state.setSplit(
      const WorkoutSplit(
        name: 'Test',
        isConfigured: true,
        days: <WorkoutDay>[
          WorkoutDay(id: 'd1', title: 'Push Day', exercises: <Exercise>[]),
        ],
      ),
    );
    state.setRoutine(Routine.empty);
    expect(await state.persistNow(), isTrue);

    final AppState second = await AppState.bootstrap();
    expect(second.routine.isPlanned, isFalse);
    expect(second.settings.routineConfigured, isTrue);
  });

  test('an unknown measure is rejected', () {
    const FoodResult food = FoodResult(
      name: 'Test',
      caloriesPer100g: 100,
      proteinPer100g: 10,
      carbsPer100g: 10,
      fatsPer100g: 1,
      sodiumPer100g: 0,
      measures: <FoodMeasure>[FoodMeasure(label: '100g', gramWeight: 100)],
    );
    expect(food.gramsFor('cup', 1), 0);
    expect(food.gramsFor('100g', 1), 100);
  });

  testWidgets('a meal date can be edited', (WidgetTester tester) async {
    _phone(tester);
    tester.view.physicalSize = const Size(430, 1200);
    final AppState state = await _state();
    state.addLog(_draft('Oats'));
    final FoodEntry entry = state.logs.single;

    await tester.pumpWidget(
      _host(state, Scaffold(body: EditLogSheet(entry: entry))),
    );
    await tester.pump();

    final DateTime now = DateTime.now();
    int expectedDay = now.day;
    if (now.day > 1) {
      await tester.tap(find.byKey(const ValueKey<String>('edit-log-date')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('${now.day - 1}').last);
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expectedDay = now.day - 1;
    }

    await tester.tap(find.text('UPDATE FUEL RECORD'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(state.logs.single.dateTime.day, expectedDay);
    expect(state.logs.single.dateTime.hour, entry.dateTime.hour);
    expect(state.logs.single.name, 'Oats');
  });

  test('the theme can follow the system', () async {
    final AppState state = await _state();
    state.setThemeMode(ThemeMode.system);
    expect(await state.persistNow(), isTrue);

    final AppState second = await AppState.bootstrap();
    expect(second.theme.value, ThemeMode.system);
  });

  test('a unit switch converts plan weights', () async {
    final AppState state = await _state();
    state.setSplit(
      const WorkoutSplit(
        name: 'Test',
        isConfigured: true,
        days: <WorkoutDay>[
          WorkoutDay(id: 'd1', title: 'Push Day', exercises: <Exercise>[_bench]),
        ],
      ),
    );
    final WorkoutDay day = state.workoutSplit.days.single;
    final double before = volumeKgOf(_bench);
    state.updateDraftSet(day, _bench, 0, weight: 60);

    state.saveSettings(state.settings.copyWith(unitSystem: 'lb'));
    final Exercise pounds = state.workoutSplit.days.single.exercises.single;
    expect(pounds.unit, 'lbs');
    expect(pounds.weight, closeTo(132.277, 0.01));
    expect(volumeKgOf(pounds), closeTo(before, 0.01));
    expect(
      state.sessionDraft!.sets['bench']!.first.weight,
      closeTo(132.277, 0.01),
    );

    state.saveSettings(state.settings.copyWith(unitSystem: 'kg'));
    final Exercise kilos = state.workoutSplit.days.single.exercises.single;
    expect(kilos.unit, 'kg');
    expect(kilos.weight, closeTo(60, 0.01));
    expect(volumeKgOf(kilos), closeTo(before, 0.01));
    expect(state.sessionDraft!.sets['bench']!.first.weight, closeTo(60, 0.01));
  });

  test('one training day counts one session', () {
    const Exercise second = Exercise(
      id: 'bench2',
      name: 'Barbell Bench Press',
      sets: 1,
      reps: '5',
      weight: 90,
      unit: 'kg',
      performedSets: <PerformedSet>[PerformedSet(weight: 90, reps: 5)],
    );
    const Exercise first = Exercise(
      id: 'bench1',
      name: 'Barbell Bench Press',
      sets: 1,
      reps: '5',
      weight: 100,
      unit: 'kg',
      performedSets: <PerformedSet>[PerformedSet(weight: 100, reps: 5)],
    );
    const WorkoutLog log = WorkoutLog(
      id: 'l1',
      date: '2026-12-01',
      dayId: 'd1',
      dayTitle: 'Push Day',
      exercises: <Exercise>[first, second],
    );

    final StrengthReport report = buildStrengthReport(
      profile: strengthProfileFrom(const UserSettings()),
      logs: const <WorkoutLog>[log],
      manualLifts: const <ManualLift>[],
    );
    final LiftStrength bench = report.lifts.firstWhere(
      (LiftStrength lift) => lift.standard.name.toLowerCase().contains('bench'),
    );
    expect(bench.sessions, 1);
  });

  test('a failed source is shown instead of no results', () {
    const FoodSearchReport failed = FoodSearchReport(
      results: <FoodResult>[],
      counts: <String, int>{},
      failed: <String>['USDA'],
    );
    expect(searchEmptyMessage(failed), contains('COULD NOT REACH USDA'));
    const FoodSearchReport empty = FoodSearchReport(
      results: <FoodResult>[],
      counts: <String, int>{},
      failed: <String>[],
    );
    expect(searchEmptyMessage(empty), contains('NO GLOBAL MATCH'));
  });

  testWidgets('the header fits a 320 px screen', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
