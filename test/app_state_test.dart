// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/models/app_backup.dart';
import 'package:gymfi_flutter/models/custom_food.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/manual_lift.dart';
import 'package:gymfi_flutter/models/progress_photo.dart';
import 'package:gymfi_flutter/models/user_settings.dart';
import 'package:gymfi_flutter/models/weight_entry.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/services/storage_service.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/util/dates.dart';
import 'package:shared_preferences/shared_preferences.dart';

FoodDraft _draft(String name, {double calories = 100}) => FoodDraft(
      name: name,
      amount: 100,
      amountType: 'grams',
      calories: calories,
      protein: 10,
      carbs: 5,
      fats: 2,
      sodium: 20,
    );

Future<AppState> _state() async {
  final StorageService storage = await StorageService.open();
  return AppState(storage);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('nutrition log', () {
    test('addLogs keeps every item in order', () async {
      final AppState state = await _state();
      state.addLogs(<FoodDraft>[_draft('Egg'), _draft('Toast'), _draft('Coffee')]);
      expect(state.logs.map((FoodEntry e) => e.name).toList(),
          <String>['Egg', 'Toast', 'Coffee']);
    });

    test('today totals only include today', () async {
      final AppState state = await _state();
      state.addLogs(<FoodDraft>[_draft('A', calories: 100), _draft('B', calories: 250)]);
      expect(state.todayTotals.calories, 350);
      expect(state.todayTotals.protein, 20);
    });

    test('update and delete work by id', () async {
      final AppState state = await _state();
      state.addLog(_draft('Egg'));
      final FoodEntry entry = state.logs.single;
      state.updateLog(entry.copyWith(calories: 999));
      expect(state.logs.single.calories, 999);
      state.deleteLog(entry.id);
      expect(state.logs, isEmpty);
    });
  });

  group('weights', () {
    test('a second weigh-in on the same day replaces the first', () async {
      final AppState state = await _state();
      state.addWeight(80, 'kg');
      state.addWeight(81.5, 'kg');
      expect(state.weightEntries, hasLength(1));
      expect(state.weightEntries.single.weight, 81.5);
    });

    test('addWeightForDate refuses to duplicate a date', () async {
      final AppState state = await _state();
      state.addWeightForDate('2026-01-01', 70, 'kg');
      state.addWeightForDate('2026-01-01', 71, 'kg');
      expect(state.weightEntries, hasLength(1));
      expect(state.weightEntries.single.weight, 70);
    });

    test('pounds are stored as canonical kilograms', () async {
      final AppState state = await _state();
      state.addWeight(176.37, 'lb');
      expect(state.weightEntries.single.weight, closeTo(80, 0.01));
      expect(state.weightEntries.single.unit, 'kg');
    });

    test('updateWeight changes the value and deleteWeight removes it', () async {
      final AppState state = await _state();
      state.addWeight(80, 'kg');
      final WeightEntry entry = state.weightEntries.single;
      state.updateWeight(entry.id, 79);
      expect(state.weightEntries.single.weight, 79);
      state.updateWeight(entry.id, 165.35, unit: 'lb');
      expect(state.weightEntries.single.weight, closeTo(75, 0.01));
      state.deleteWeight(entry.id);
      expect(state.weightEntries, isEmpty);
    });
  });

  group('progress photos', () {
    test('a photo note survives a reload', () async {
      final AppState state = await _state();
      state.progressPhotos = <ProgressPhoto>[
        const ProgressPhoto(
          id: 'p1',
          date: '2026-12-11',
          imageUrl: 'data:image/png;base64,AAAA',
        ),
      ];
      state.setPhotoNote('p1', '  First striations  ');
      expect(state.progressPhotos.single.note, 'First striations');
      await state.persistNow();

      final AppState reloaded = await _state();
      await reloaded.load();
      expect(reloaded.progressPhotos.single.note, 'First striations');

      reloaded.setPhotoNote('p1', '');
      expect(reloaded.progressPhotos.single.note, isEmpty);
    });

    test('photos are listed newest first and weigh-ins oldest first', () async {
      final AppState state = await _state();
      state.progressPhotos = <ProgressPhoto>[
        const ProgressPhoto(id: 'a', date: '2026-10-01', imageUrl: 'a'),
        const ProgressPhoto(id: 'b', date: '2026-12-11', imageUrl: 'b'),
        const ProgressPhoto(id: 'c', date: '2026-11-02', imageUrl: 'c'),
      ];
      expect(
        state.photosNewestFirst.map((ProgressPhoto photo) => photo.id).toList(),
        <String>['b', 'c', 'a'],
      );

      state.addWeightForDate('2026-11-02', 78, 'kg');
      state.addWeightForDate('2026-10-01', 80, 'kg');
      state.addWeightForDate('2026-12-11', 76, 'kg');
      expect(
        state.weightsOldestFirst.map((WeightEntry entry) => entry.date).toList(),
        <String>['2026-10-01', '2026-11-02', '2026-12-11'],
      );
    });
  });

  group('training', () {
    test('a session can only be logged once per day', () async {
      final AppState state = await _state();
      const WorkoutDay day = WorkoutDay(
        id: 'd1',
        title: 'Push Day',
        exercises: <Exercise>[
          Exercise(id: 'e1', name: 'Bench', sets: 3, reps: '10', weight: 60, unit: 'kg'),
        ],
      );
      state.updateDraftSet(day, day.exercises.single, 0, done: true);
      state.completeWorkout(day);
      state.completeWorkout(day);
      expect(state.workoutLogs, hasLength(1));
      expect(state.isWorkoutCompletedToday('d1'), isTrue);
      expect(state.workoutLogForDateKey(dateKeyOf(DateTime.now()))!.dayTitle, 'Push Day');
    });

    test('exercises can be added, updated and removed', () async {
      final AppState state = await _state();
      state.saveSettings(state.settings.copyWith(unitSystem: 'lb'));
      state.addExercise('1', 'Squat');
      final Exercise exercise = state.workoutSplit.days.first.exercises.single;
      expect(exercise.unit, 'lbs');
      state.updateExercise('1', exercise.copyWith(weight: 100));
      expect(state.workoutSplit.days.first.exercises.single.weight, 100);
      state.deleteExercise('1', exercise.id);
      expect(state.workoutSplit.days.first.exercises, isEmpty);
    });

    test('days can be reordered', () async {
      final AppState state = await _state();
      state.setSplit(
        const WorkoutSplit(
          name: 'Test',
          isConfigured: true,
          days: <WorkoutDay>[
            WorkoutDay(id: 'a', title: 'Push Day', exercises: <Exercise>[]),
            WorkoutDay(id: 'b', title: 'Pull Day', exercises: <Exercise>[]),
            WorkoutDay(id: 'c', title: 'Leg Day', exercises: <Exercise>[]),
          ],
        ),
      );

      state.moveDay('c', 'a');
      expect(
        state.workoutSplit.days.map((WorkoutDay day) => day.id).toList(),
        <String>['c', 'a', 'b'],
      );

      state.moveDay('a', 'b');
      expect(
        state.workoutSplit.days.map((WorkoutDay day) => day.id).toList(),
        <String>['c', 'b', 'a'],
      );
    });

    test('a new day is appended and returned', () async {
      final AppState state = await _state();
      final String id = state.addDay('Arms');
      expect(state.workoutSplit.days.last.id, id);
      expect(state.workoutSplit.days.last.title, 'Arms');
    });

    test('the last remaining day cannot be deleted', () async {
      final AppState state = await _state();
      state.setSplit(
        const WorkoutSplit(
          name: 'Single',
          isConfigured: true,
          days: <WorkoutDay>[
            WorkoutDay(id: 'only', title: 'Full Body', exercises: <Exercise>[]),
          ],
        ),
      );
      expect(state.deleteDay('only'), isFalse);
      expect(state.workoutSplit.days, hasLength(1));
    });
  });

  group('manual strength lifts', () {
    test('a manual PR survives a reload', () async {
      final AppState state = await _state();
      state.addManualLift(
        const ManualLift(
          id: 'pr1',
          liftId: 'bench_press',
          weightKg: 100,
          reps: 5,
          date: '2026-12-10',
        ),
      );
      await state.persistNow();

      final AppState reloaded = await _state();
      await reloaded.load();
      expect(reloaded.manualLifts, hasLength(1));
      expect(reloaded.manualLifts.single.liftId, 'bench_press');
      expect(reloaded.manualLifts.single.weightKg, 100);
      expect(reloaded.manualLifts.single.reps, 5);
      expect(reloaded.manualLifts.single.date, '2026-12-10');
    });

    test('deleting a manual PR removes only that entry', () async {
      final AppState state = await _state();
      state.addManualLift(
        const ManualLift(
          id: 'a',
          liftId: 'bench_press',
          weightKg: 100,
          reps: 5,
          date: '2026-12-10',
        ),
      );
      state.addManualLift(
        const ManualLift(
          id: 'b',
          liftId: 'back_squat',
          weightKg: 140,
          reps: 5,
          date: '2026-12-10',
        ),
      );
      state.deleteManualLift('a');
      expect(state.manualLifts.single.id, 'b');
    });
  });

  group('persistence', () {
    test('bootstrap restores persisted settings', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageService.kSettings:
            '{"dailyCalories":3000,"dailyProtein":180,"name":"Ardit"}',
        StorageService.kTheme: 'dark',
      });
      final AppState state = await AppState.bootstrap();
      expect(state.settings.name, 'Ardit');
      expect(state.settings.dailyCalories, 3000);
      expect(state.theme.value.name, 'dark');
    });

    test('first launch is light even when a legacy dark value is stored', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'gymfi_theme': 'dark',
      });
      final AppState state = await AppState.bootstrap();
      expect(state.theme.value.name, 'light');
    });

    test('persistNow writes every gymfi key', () async {
      final AppState state = await _state();
      state.saveSettings(const UserSettings(name: 'Sam', dailyCalories: 2100));
      state.addLog(_draft('Food'));
      await state.persistNow();

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      for (final String key in StorageService.allKeys) {
        expect(prefs.getString(key), isNotNull, reason: 'missing $key');
      }
      final List<dynamic> logs = jsonDecode(prefs.getString(StorageService.kLogs)!) as List<dynamic>;
      expect(logs, hasLength(1));
      expect(prefs.getString(StorageService.kTheme), 'light');
    });

    test('an immediate meal save is on disk without the debounce', () async {
      final AppState state = await _state();
      state.addLog(_draft('Egg'));

      final bool saved = await state.pendingSave;
      expect(saved, isTrue);
      expect(state.lastSaveMicros, greaterThan(0));

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(StorageService.kLogs), contains('Egg'));
    });

    test('a rapid burst of meals loses nothing', () async {
      final AppState state = await _state();
      for (int i = 0; i < 20; i++) {
        state.addLog(_draft('Food $i'));
      }
      await state.pendingSave;

      final AppState reloaded = await _state();
      await reloaded.load();
      expect(reloaded.logs, hasLength(20));
      expect(reloaded.logs.first.name, 'Food 19');
      expect(reloaded.logs.last.name, 'Food 0');
    });

    test('a meal and a weight saved together both reach the reload', () async {
      final AppState state = await _state();
      state.addLog(_draft('Egg'));
      state.addWeight(80, 'kg');
      await state.pendingSave;

      final AppState reloaded = await _state();
      await reloaded.load();
      expect(reloaded.logs.single.name, 'Egg');
      expect(reloaded.weightEntries.single.weight, 80);
    });

    test('survives corrupt JSON in preferences', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageService.kLogs: 'not json',
        StorageService.kSettings: '[]',
      });
      final AppState state = await AppState.bootstrap();
      expect(state.logs, isEmpty);
      expect(state.settings.dailyCalories, 2500);
    });
  });

  group('backup', () {
    test('buildBackup captures the whole vault', () async {
      final AppState state = await _state();
      state.saveSettings(const UserSettings(
        name: 'Ardit',
        dailyCalories: 2600,
        unitSystem: 'lb',
        heightCm: 180,
        weightKg: 82,
        weeklyGoal: 5,
        goal: 'build',
        onboardingComplete: true,
      ));
      state.addLog(_draft('Egg'));
      state.addWeight(80, 'kg');
      final AppBackup backup = await state.buildBackup();
      expect(backup.settings.name, 'Ardit');
      expect(backup.settings.unit, 'lb');
      expect(backup.settings.heightCm, 180);
      // The latest weigh-in wins over the stale profile number.
      expect(backup.settings.weightKg, 80);
      expect(backup.settings.weeklyGoal, 5);
      expect(backup.settings.goal, 'build');
      expect(backup.settings.onboardingComplete, isTrue);
      expect(backup.logs, hasLength(1));
      expect(backup.weightEntries, hasLength(1));
      expect(backup.workoutSplit.days, isNotEmpty);
    });

    test('restore replaces collections and settings', () async {
      final AppState state = await _state();
      state.addLog(_draft('Old'));
      final AppBackup backup = AppBackup(
        timestamp: '2026-12-08T10:00:00.000Z',
        settings: const UserSettings(name: 'Restored', dailyCalories: 1800),
        logs: <FoodEntry>[
          const FoodEntry(
            id: 'l1',
            name: 'New',
            calories: 50,
            protein: 1,
            carbs: 1,
            fats: 1,
            sodium: 1,
            amount: 1,
            amountType: 'piece',
            timestamp: 0,
          ),
        ],
        customFoods: const <CustomFood>[],
        workoutSplit: WorkoutSplit.initial,
        workoutLogs: const <WorkoutLog>[],
        weightEntries: const <WeightEntry>[],
        progressPhotos: const <ProgressPhoto>[],
      );
      await state.restore(backup);
      expect(state.settings.name, 'Restored');
      expect(state.logs, hasLength(1));
      expect(state.logs.single.name, 'New');
    });
  });

  group('day marks', () {
    test('marking a day stores it and marking again clears it', () async {
      final AppState state = await _state();
      state.setDayMark('2026-12-07', 'trained');
      expect(state.dayMarkFor('2026-12-07'), 'trained');
      state.setDayMark('2026-12-07', 'trained');
      expect(state.dayMarkFor('2026-12-07'), isNull);
      state.setDayMark('2026-12-08', 'nonsense');
      expect(state.dayMarkFor('2026-12-08'), isNull);
      await state.persistNow();
    });

    test('skip mark is stored like every other mark', () async {
      final AppState state = await _state();
      state.setDayMark('2026-12-09', 'skip');
      expect(state.dayMarkFor('2026-12-09'), 'skip');
      await state.persistNow();

      final AppState reloaded = await _state();
      await reloaded.load();
      expect(reloaded.dayMarkFor('2026-12-09'), 'skip');
    });

    test('day marks survive a reload and reach the backup', () async {
      final AppState state = await _state();
      state.setDayMark('2026-12-06', 'sick');
      await state.persistNow();

      final AppState reloaded = await _state();
      await reloaded.load();
      expect(reloaded.dayMarkFor('2026-12-06'), 'sick');

      final AppBackup backup = await reloaded.buildBackup();
      expect(backup.dayMarks['2026-12-06'], 'sick');
    });

    test('the heat tone survives settings and rejects unknown values', () async {
      final AppState state = await _state();
      state.saveSettings(state.settings.copyWith(heatTone: 'blue'));
      await state.persistNow();

      final AppState reloaded = await _state();
      await reloaded.load();
      expect(reloaded.settings.heatTone, 'blue');
      expect(
        UserSettings.fromJson(<String, dynamic>{'heatTone': 'chartreuse'}).heatTone,
        'green',
      );
    });
  });
}
