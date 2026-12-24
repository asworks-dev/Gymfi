// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/services/storage_service.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/util/dates.dart';
import 'package:gymfi_flutter/util/training_stats.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppState state = await AppState.bootstrap();
  state.saveSettings(
    state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
  );
  return state;
}

WorkoutDay _day(String id, String title, List<Exercise> exercises) =>
    WorkoutDay(id: id, title: title, exercises: exercises);

const Exercise _bench = Exercise(
  id: 'bench',
  name: 'Barbell Bench Press',
  sets: 3,
  reps: '10',
  weight: 60,
  unit: 'kg',
);

class _FailingStorage extends StorageService {
  _FailingStorage(super.prefs);

  @override
  Future<bool> write(String key, String value) async => false;

  @override
  Future<bool> writeAll(Map<String, String> values) async => false;
}

void main() {
  test('an imperial exercise keeps its unit through a save and a reload',
      () async {
    final AppState first = await _state();
    first.saveSettings(first.settings.copyWith(unitSystem: 'lb'));
    first.setSplit(
      const WorkoutSplit(
        name: 'Test',
        isConfigured: true,
        days: <WorkoutDay>[
          WorkoutDay(id: 'd1', title: 'Push Day', exercises: <Exercise>[]),
        ],
      ),
    );
    first.addExercise('d1', 'Squat');
    final Exercise created = first.workoutSplit.days.single.exercises.single;
    expect(created.unit, 'lbs');
    first.updateExercise('d1', created.copyWith(weight: 100));
    final Exercise before = first.workoutSplit.days.single.exercises.single;
    final double beforeVolume = volumeKgOf(before);
    expect(await first.persistNow(), isTrue);

    final AppState second = await AppState.bootstrap();
    final Exercise reloaded = second.workoutSplit.days.single.exercises.single;
    expect(reloaded.unit, 'lbs');
    expect(reloaded.weight, 100);
    expect(volumeKgOf(reloaded), closeTo(beforeVolume, 0.001));

    final Exercise old = Exercise.fromJson(<String, dynamic>{
      'id': 'old',
      'name': 'Squat',
      'sets': 3,
      'reps': '5',
      'weight': 100,
      'unit': 'lb',
    });
    expect(old.unit, 'lbs');
  });

  test('a log keeps every performed set', () async {
    final AppState state = await _state();
    final WorkoutDay day = _day('d1', 'Push Day', <Exercise>[_bench]);

    state.updateDraftSet(day, _bench, 0, weight: 60, reps: 10, done: true);
    state.updateDraftSet(day, _bench, 1, weight: 65, reps: 8, done: true);
    state.updateDraftSet(day, _bench, 2, weight: 70, reps: 6, done: true);

    final WorkoutLog? log = state.completeWorkout(day);
    expect(log, isNotNull);
    final Exercise logged = log!.exercises.single;
    expect(logged.performedSets.length, 3);
    expect(logged.performedSets.map((PerformedSet s) => s.weight), <double>[60, 65, 70]);
    expect(logged.performedSets.map((PerformedSet s) => s.reps), <int>[10, 8, 6]);
    expect(sessionSets(log), 3);
    expect(sessionVolumeKg(log), closeTo(60 * 10 + 65 * 8 + 70 * 6, 0.001));
    expect(volumeKgOf(logged), closeTo(1540, 0.001));
  });

  test('untouched exercises are not logged', () async {
    final AppState state = await _state();
    const Exercise pull = Exercise(
      id: 'pull',
      name: 'Barbell Row',
      sets: 3,
      reps: '10',
      weight: 40,
      unit: 'kg',
    );
    final WorkoutDay day = _day('d1', 'Push Day', <Exercise>[_bench, pull]);

    state.updateDraftSet(day, _bench, 0, weight: 60, reps: 10, done: true);
    final WorkoutLog? log = state.completeWorkout(day);
    expect(log, isNotNull);
    expect(log!.exercises, hasLength(1));
    expect(log.exercises.single.name, 'Barbell Bench Press');
    expect(log.exercises.single.performedSets, hasLength(1));
  });

  test('two sessions on one date undo one at a time', () async {
    final AppState state = await _state();
    const Exercise pull = Exercise(
      id: 'pull',
      name: 'Barbell Row',
      sets: 3,
      reps: '10',
      weight: 40,
      unit: 'kg',
    );
    final WorkoutDay push = _day('d1', 'Push Day', <Exercise>[_bench]);
    final WorkoutDay pullDay = _day('d2', 'Pull Day', <Exercise>[pull]);

    // A session is logged before the next day's draft replaces it, which is
    // how two-a-day training is entered in the app.
    state.updateDraftSet(push, _bench, 0, done: true);
    final WorkoutLog? first = state.completeWorkout(push);
    state.updateDraftSet(pullDay, pull, 0, done: true);
    final WorkoutLog? second = state.completeWorkout(pullDay);
    expect(first, isNotNull);
    expect(second, isNotNull);
    expect(state.workoutLogs, hasLength(2));
    expect(state.workoutLogForDateKeyAndDay(dateKeyOf(DateTime.now()), 'd1'), isNotNull);
    expect(state.workoutLogForDateKeyAndDay(dateKeyOf(DateTime.now()), 'd2'), isNotNull);

    state.deleteWorkoutLog(first!.id);
    expect(state.workoutLogs, hasLength(1));
    expect(state.workoutLogs.single.id, second!.id);
    expect(state.workoutLogForDateKeyAndDay(dateKeyOf(DateTime.now()), 'd1'), isNull);
    expect(state.workoutLogForDateKeyAndDay(dateKeyOf(DateTime.now()), 'd2'), isNotNull);
  });

  test('a failed write is reported', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final AppState state = AppState(_FailingStorage(prefs));
    final bool saved = await state.persistNow();
    expect(saved, isFalse);
    expect(state.storageError.value, isNotNull);
    state.dispose();
  });
}
