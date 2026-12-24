// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/models/app_backup.dart';
import 'package:gymfi_flutter/models/catalog_exercise.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/manual_lift.dart';
import 'package:gymfi_flutter/models/routine.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/services/backup_service.dart';
import 'package:gymfi_flutter/sheets/edit_log_sheet.dart';
import 'package:gymfi_flutter/sheets/edit_profile_sheet.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/theme/app_theme.dart';
import 'package:gymfi_flutter/strength/profile_adapter.dart';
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

const WorkoutSplit _split = WorkoutSplit(
  name: 'Test',
  isConfigured: true,
  days: <WorkoutDay>[
    WorkoutDay(id: 'd1', title: 'Push Day', exercises: <Exercise>[]),
    WorkoutDay(id: 'd2', title: 'Pull Day', exercises: <Exercise>[]),
  ],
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
        home: Scaffold(body: child),
      ),
    );

void main() {
  test('a weigh-in reaches every bodyweight reader', () async {
    final AppState state = await _state();
    state.addWeight(80, 'kg');

    expect(state.latestWeightKg, closeTo(80, 0.001));
    expect(state.settings.weightKg, closeTo(80, 0.001));
    final StrengthProfile profile = strengthProfileFrom(state.settings);
    expect(profile.isValid, isTrue);
    expect(profile.weightKg, closeTo(80, 0.001));
  });

  test('a legacy pound weigh-in lands in settings as kilograms', () async {
    final AppState state = await _state();
    state.addWeight(176.37, 'lb');

    expect(state.latestWeightKg, closeTo(80, 0.01));
    expect(state.settings.weightKg, closeTo(80, 0.01));
  });

  test('a backup carries the complete profile', () async {
    final AppState state = await _state();
    state.setSplit(_split);
    state.setRoutine(
      const Routine(<String?>['d1', Routine.rest, Routine.rest, Routine.rest, Routine.rest, Routine.rest, Routine.rest]),
    );
    state.addCustomExercise(
      const CatalogExercise(
        id: 'custom1',
        name: 'Landmine Press',
        primary: 'shoulder',
        custom: true,
      ),
    );
    state.toggleFavourite('lib1');
    state.addManualLift(
      const ManualLift(
        id: 'pr1',
        liftId: 'bench',
        weightKg: 100,
        reps: 5,
        date: '2026-12-01',
      ),
    );

    final AppBackup backup = await state.buildBackup();
    expect(backup.routine.slots.first, 'd1');
    expect(backup.manualLifts, hasLength(1));
    expect(backup.customExercises, hasLength(1));
    expect(backup.favouriteExercises, contains('lib1'));
    expect(backup.workoutSplit.days, hasLength(2));

    final String encoded = const BackupService().encode(backup);
    final AppBackup decoded = const BackupService().decode(encoded);
    expect(decoded.routine.slots.first, 'd1');
    expect(decoded.manualLifts.single.weightKg, 100);
    expect(decoded.customExercises.single.name, 'Landmine Press');
    expect(decoded.favouriteExercises, contains('lib1'));

    final AppState second = await _state();
    expect(await second.restore(decoded), isTrue);
    expect(second.routine.slots.first, 'd1');
    expect(second.manualLifts.single.id, 'pr1');
    expect(second.customExercises.single.id, 'custom1');
    expect(second.favouriteExercises, contains('lib1'));
    expect(second.workoutSplit.days, hasLength(2));
  });

  test('a foreign JSON file is refused', () {
    const BackupService service = BackupService();
    expect(
      () => service.decode('{"random":"json"}'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => service.decode(
        '{"version":"1.0","timestamp":"2026-01-01","settings":{},"workoutSplit":{}}',
      ),
      returnsNormally,
    );
    expect(
      () => service.decode(
        '{"version":"2.0","timestamp":"2026-01-01","settings":{},"workoutSplit":{}}',
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('a zero or negative weight is ignored', () async {
    final AppState state = await _state();
    state.addWeight(0, 'kg');
    state.addWeight(-5, 'kg');
    state.addWeightForDate('2026-01-01', 0, 'kg');
    expect(state.weightEntries, isEmpty);

    state.addWeight(80, 'kg');
    state.addWeight(0, 'kg');
    expect(state.weightEntries, hasLength(1));
    expect(state.weightEntries.single.weight, closeTo(80, 0.001));
  });

  testWidgets('saving the profile without a change adds no weigh-in',
      (WidgetTester tester) async {
    _phone(tester);
    final AppState state = await _state();
    state.addWeight(80, 'kg');
    expect(state.weightEntries, hasLength(1));

    await tester.pumpWidget(_host(state, const EditProfileSheet()));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('save-profile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(state.weightEntries, hasLength(1));
    expect(state.weightEntries.single.weight, closeTo(80, 0.001));
  });

  testWidgets('a blank food name is refused', (WidgetTester tester) async {
    _phone(tester);
    tester.view.physicalSize = const Size(430, 1600);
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
    final FoodEntry entry = state.logs.single;

    await tester.pumpWidget(_host(state, EditLogSheet(entry: entry)));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pump();
    await tester.tap(find.text('UPDATE FUEL RECORD'));
    await tester.pump();

    expect(state.logs.single.name, 'Oats');
    expect(find.text('ENTER A FOOD NAME'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('consistency follows the routine', (WidgetTester tester) async {
    _phone(tester);
    final AppState state = await _state();
    state.setSplit(_split);
    final int todayIndex = DateTime.now().weekday - 1;
    final List<String?> slots = List<String?>.filled(7, Routine.rest);
    slots[todayIndex] = 'd2';
    state.setRoutine(Routine(slots));

    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('nav-consistency')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('PULL DAY'), findsOneWidget);
    expect(find.text('PUSH DAY'), findsNothing);
  });
}
