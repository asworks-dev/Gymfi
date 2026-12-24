// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/data/exercise_catalog.dart';
import 'package:gymfi_flutter/models/catalog_exercise.dart';
import 'package:gymfi_flutter/models/routine.dart';
import 'package:gymfi_flutter/models/session_draft.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const CatalogExercise _bench = CatalogExercise(
  id: 'EIeI8Vf',
  name: 'Barbell Bench Press',
  primary: 'chest',
  secondary: <String>['triceps'],
  equipment: 'Barbell',
  difficulty: 'Intermediate',
  art: 'bench-press',
  steps: <String>['Set up on the bench.', 'Press the bar up.'],
);

Future<AppState> _trainState({bool withExercise = false}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppState state = await AppState.bootstrap();
  state.saveSettings(
    state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
  );
  state.setSplit(
    const WorkoutSplit(
      name: 'Matched',
      isConfigured: true,
      days: <WorkoutDay>[
        WorkoutDay(id: 'push', title: 'Push Day', exercises: <Exercise>[]),
      ],
    ),
  );
  state.setRoutine(
    const Routine(<String?>['push', Routine.rest, 'push', Routine.rest, 'push', null, null]),
  );
  if (withExercise) state.addLibraryExercise('push', _bench, sets: 2);
  return state;
}

/// Pumps a few frames without waiting for animations to settle: the artwork
/// spinner never stops, so `pumpAndSettle` would time out.
Future<void> _frames(WidgetTester tester, [int count = 8]) async {
  for (int i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _openTrain(WidgetTester tester, AppState state) async {
  // Asset reads are real I/O, so they need runAsync inside a widget test.
  await tester.runAsync(() => ExerciseCatalog.load());
  tester.view.physicalSize = const Size(430, 932);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(GymFiApp(state: state));
  await _frames(tester);
  await tester.tap(find.byKey(const ValueKey<String>('nav-train')));
  await _frames(tester);
}

Future<void> _openPicker(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('train-add-exercise')));
  await _frames(tester);
}

void main() {
  testWidgets('exercise picker filters by search and body part',
      (WidgetTester tester) async {
    final AppState state = await _trainState();
    await _openTrain(tester, state);
    await _openPicker(tester);

    expect(find.text('ADD EXERCISE'), findsWidgets);
    await tester.enterText(find.byType(TextField).first, 'bench');
    await _frames(tester);
    expect(find.text('Barbell Bench Press'), findsWidgets);

    // "Back" is the second chip and stays on screen at phone width; the bench
    // press does not train it, so the row must leave the list.
    await tester.tap(find.text('BACK').first);
    await _frames(tester);
    expect(find.text('Barbell Bench Press'), findsNothing);
  });

  testWidgets('custom exercise is created and added to the day',
      (WidgetTester tester) async {
    final AppState state = await _trainState();
    await _openTrain(tester, state);
    await _openPicker(tester);

    await tester.tap(find.text('CREATE CUSTOM EXERCISE'));
    await _frames(tester);
    expect(find.text('NEW EXERCISE'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'Landmine Press');
    await tester.tap(find.text('CREATE EXERCISE'));
    await _frames(tester);

    expect(state.customExercises, hasLength(1));
    expect(state.customExercises.single.name, 'Landmine Press');
    expect(state.workoutSplit.days.single.exercises.single.name, 'Landmine Press');
  });

  testWidgets('a day logs the sets you actually did',
      (WidgetTester tester) async {
    final AppState state = await _trainState(withExercise: true);
    await _openTrain(tester, state);

    await tester.tap(find.text('Barbell Bench Press'));
    await _frames(tester);
    expect(find.text('HOW TO'), findsOneWidget);

    final Finder firstDone = find.byKey(const ValueKey<String>('set-done-0'));
    await tester.ensureVisible(firstDone);
    await tester.pump();
    await tester.tap(firstDone);
    await _frames(tester);

    final Finder weight = find.byKey(const ValueKey<String>('set-weight-0'));
    await tester.ensureVisible(weight);
    await tester.pump();
    await tester.enterText(weight, '62.5');
    await _frames(tester);

    // Close the sheet without finishing the second set.
    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await _frames(tester);

    final Finder logDay = find.byKey(const ValueKey<String>('train-log-day'));
    await tester.ensureVisible(logDay);
    await tester.pump();
    await tester.tap(logDay);
    await _frames(tester);

    await tester.tap(find.byKey(const ValueKey<String>('confirm-sheet-ok')));
    await _frames(tester);

    // A logged day opens with its recap.
    expect(find.text('SESSION COMPLETE'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('recap-done')));
    await _frames(tester);

    expect(state.workoutLogs, hasLength(1));
    final Exercise logged = state.workoutLogs.single.exercises.single;
    expect(logged.sets, 1);
    expect(logged.weight, 62.5);
  });

  testWidgets('set done finishes one set at a time',
      (WidgetTester tester) async {
    final AppState state = await _trainState(withExercise: true);
    await _openTrain(tester, state);
    await tester.tap(find.text('Barbell Bench Press'));
    await _frames(tester);

    final Finder footer = find.byKey(const ValueKey<String>('exercise-done'));
    expect(find.text('SET DONE'), findsOneWidget);

    await tester.tap(footer);
    await _frames(tester);
    WorkoutDay day = state.workoutSplit.days.single;
    expect(state.setsFor(day, day.exercises.single).first.done, isTrue);
    expect(state.isDraftChecked(day, day.exercises.single), isFalse);
    expect(find.text('SET DONE'), findsOneWidget);

    await tester.tap(footer);
    await _frames(tester);
    day = state.workoutSplit.days.single;
    expect(
      state.setsFor(day, day.exercises.single).every((SetEntry set) => set.done),
      isTrue,
    );
    expect(state.isDraftChecked(day, day.exercises.single), isTrue);
    expect(find.text('DONE'), findsWidgets);

    // With every set done the same button just closes the sheet.
    await tester.tap(footer);
    await _frames(tester);
    expect(find.text('HOW TO'), findsNothing);
  });

  testWidgets('the row checkbox marks every set after a confirm',
      (WidgetTester tester) async {
    final AppState state = await _trainState(withExercise: true);
    await _openTrain(tester, state);
    final WorkoutDay day = state.workoutSplit.days.single;
    final String id = day.exercises.single.id;

    await tester.tap(find.byKey(ValueKey<String>('train-exercise-check-$id')));
    await _frames(tester);
    expect(
      find.textContaining('All 2 sets will count as complete'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey<String>('confirm-sheet-ok')));
    await _frames(tester);

    final WorkoutDay after = state.workoutSplit.days.single;
    expect(state.isDraftChecked(after, after.exercises.single), isTrue);
    expect(
      state.setsFor(after, after.exercises.single).every((SetEntry set) => set.done),
      isTrue,
    );
  });

  testWidgets('ticking every set marks the exercise done',
      (WidgetTester tester) async {
    final AppState state = await _trainState(withExercise: true);
    await _openTrain(tester, state);
    await tester.tap(find.text('Barbell Bench Press'));
    await _frames(tester);

    for (int i = 0; i < 2; i++) {
      final Finder done = find.byKey(ValueKey<String>('set-done-$i'));
      await tester.ensureVisible(done);
      await tester.pump();
      await tester.tap(done);
      await _frames(tester);
    }

    final WorkoutDay day = state.workoutSplit.days.single;
    expect(state.isDraftChecked(day, day.exercises.single), isTrue);
    expect(find.text('DONE'), findsWidgets);
  });

  testWidgets('the mark-all rule is explained once a day',
      (WidgetTester tester) async {
    final AppState state = await _trainState(withExercise: true);
    state.addLibraryExercise('push', _bench, sets: 1);
    await _openTrain(tester, state);
    final WorkoutDay day = state.workoutSplit.days.single;
    final String first = day.exercises[0].id;
    final String second = day.exercises[1].id;

    final Finder firstCheck =
        find.byKey(ValueKey<String>('train-exercise-check-$first'));
    await tester.ensureVisible(firstCheck);
    await tester.pump();
    await tester.tap(firstCheck);
    await _frames(tester);
    await tester.tap(find.byKey(const ValueKey<String>('confirm-sheet-ok')));
    await _frames(tester);

    final Finder secondCheck =
        find.byKey(ValueKey<String>('train-exercise-check-$second'));
    await tester.ensureVisible(secondCheck);
    await tester.pump();
    await tester.tap(secondCheck);
    await _frames(tester);

    expect(find.byKey(const ValueKey<String>('confirm-sheet-ok')), findsNothing);
    final WorkoutDay after = state.workoutSplit.days.single;
    expect(state.isDraftChecked(after, after.exercises[1]), isTrue);
  });

  testWidgets('manual week setup shows the templates',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(
      state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
    );
    await _openTrain(tester, state);

    await tester.tap(find.byKey(const ValueKey<String>('setup-mode-manual')));
    await _frames(tester);

    expect(find.text('PUSH / PULL / LEGS'), findsOneWidget);
    expect(find.text('UPPER / LOWER'), findsOneWidget);
  });

  test('an exercise keeps its note through a save', () async {
    final AppState state = await _trainState(withExercise: true);
    final String id = state.workoutSplit.days.single.exercises.single.id;
    state.setExerciseNote('push', id, 'Elbows tucked', pinned: false);

    final WorkoutSplit copy = WorkoutSplit.fromJson(state.workoutSplit.toJson());
    expect(copy.days.single.exercises.single.note, 'Elbows tucked');
    expect(copy.days.single.exercises.single.notePinned, isFalse);
  });

  test('undo log keeps the session so more work can be logged', () async {
    final AppState state = await _trainState(withExercise: true);
    final WorkoutDay day = state.workoutSplit.days.single;
    state.updateDraftSet(day, day.exercises.single, 0, done: true);
    final WorkoutLog? first = state.completeWorkout(day);
    expect(first, isNotNull);
    expect(state.workoutLogs, hasLength(1));

    state.deleteWorkoutLog(first!.id);
    expect(state.workoutLogs, isEmpty);

    state.completeWorkout(day);
    expect(state.workoutLogs, hasLength(1));
  });

  test('a day keeps its icon and note through a save', () async {
    final AppState state = await _trainState();
    state.setDayIcon('push', 'power');
    state.setDayNote('push', 'Elbows tucked', pinned: false);

    final WorkoutSplit copy = WorkoutSplit.fromJson(state.workoutSplit.toJson());
    expect(copy.days.single.icon, 'power');
    expect(copy.days.single.note, 'Elbows tucked');
    expect(copy.days.single.notePinned, isFalse);
  });

  test('an exercise can move to a new index', () async {
    final AppState state = await _trainState(withExercise: true);
    state.addLibraryExercise('push', _bench, sets: 1);
    final String first = state.workoutSplit.days.single.exercises.first.id;

    state.moveExerciseTo('push', first, 1);
    expect(state.workoutSplit.days.single.exercises.last.id, first);

    state.moveExerciseTo('push', first, 0);
    expect(state.workoutSplit.days.single.exercises.first.id, first);
  });

  testWidgets('custom exercise keeps the how-to from the advanced section',
      (WidgetTester tester) async {
    final AppState state = await _trainState();
    await _openTrain(tester, state);
    await _openPicker(tester);

    await tester.tap(find.text('CREATE CUSTOM EXERCISE'));
    await _frames(tester);

    await tester.enterText(find.byType(TextField).last, 'Landmine Press');
    await tester.tap(find.text('ADVANCED'));
    await _frames(tester);
    await tester.enterText(
      find.byKey(const ValueKey<String>('custom-how-to')),
      'Hold the bar\nPress up',
    );
    await tester.tap(find.text('CREATE EXERCISE'));
    await _frames(tester);

    expect(state.customExercises.single.steps, <String>['Hold the bar', 'Press up']);
  });

  test('a day note is pinned or one-off', () async {
    final AppState state = await _trainState();
    state.setDayNote('push', 'Hands closer', pinned: true);
    expect(state.workoutSplit.days.single.note, 'Hands closer');
    expect(state.workoutSplit.days.single.notePinned, isTrue);

    state.setDayNote('push', 'Hands closer', pinned: false);
    expect(state.workoutSplit.days.single.notePinned, isFalse);

    state.clearDayNote('push');
    expect(state.workoutSplit.days.single.note, isEmpty);
  });
}
