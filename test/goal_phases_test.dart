// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/models/app_backup.dart';
import 'package:gymfi_flutter/models/goal_phase.dart';
import 'package:gymfi_flutter/models/user_settings.dart';
import 'package:gymfi_flutter/models/weight_entry.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/util/dates.dart';
import 'package:gymfi_flutter/util/goal_phases.dart';
import 'package:gymfi_flutter/util/progress_labels.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  return AppState.bootstrap();
}

/// Three weigh-ins over one cut: 80 → 78 → 76 kg.
Future<AppState> _cut() async {
  final AppState state = await _state();
  state.saveSettings(state.settings.copyWith(goal: 'lose'));
  state.addWeightForDate('2026-10-01', 80, 'kg');
  state.addWeightForDate('2026-11-02', 78, 'kg');
  state.addWeightForDate('2026-12-11', 76, 'kg');
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GoalPhase', () {
    test('a saved list round trips through settings JSON', () {
      const UserSettings settings = UserSettings(
        goal: 'recomp',
        goalPhases: <GoalPhase>[
          GoalPhase(id: 'a', goal: 'lose', startDate: '2025-01-06'),
          GoalPhase(id: 'b', goal: 'build', startDate: '2025-06-02'),
          GoalPhase(id: 'c', goal: 'recomp', startDate: '2026-01-05'),
        ],
      );
      final UserSettings copy = UserSettings.fromJson(settings.toJson());
      expect(
        copy.goalPhases.map((GoalPhase phase) => phase.goal).toList(),
        <String>['lose', 'build', 'recomp'],
      );
      expect(copy.goalPhases.last.startDate, '2026-01-05');
      expect(copy.goalPhases.first.inferred, isFalse);
      expect(const UserSettings().goalPhases, isEmpty);
    });

    test('an unknown goal reads as maintain', () {
      final UserSettings copy = UserSettings.fromJson(<String, dynamic>{
        'goalPhases': <dynamic>[
          <String, dynamic>{
            'id': 'x',
            'goal': 'shred',
            'startDate': '2026-01-01',
          },
          <String, dynamic>{'id': 'y', 'goal': 'lose', 'startDate': ''},
        ],
      });
      expect(copy.goalPhases, hasLength(1));
      expect(copy.goalPhases.single.goal, 'maintain');
    });
  });

  group('effective phases', () {
    test('a profile without a list reads as one phase from the first weigh-in', () {
      final List<GoalPhase> phases = effectiveGoalPhases(
        const UserSettings(goal: 'lose'),
        <WeightEntry>[
          const WeightEntry(id: 'w1', date: '2026-10-01', weight: 80, unit: 'kg'),
        ],
      );
      expect(phases, hasLength(1));
      expect(phases.single.id, implicitPhaseId);
      expect(phases.single.goal, 'lose');
      expect(phases.single.startDate, '2026-10-01');
      expect(phases.single.inferred, isTrue);
    });

    test('with no weigh-ins the single phase starts today', () {
      final List<GoalPhase> phases = effectiveGoalPhases(
        const UserSettings(goal: 'build'),
        const <WeightEntry>[],
        now: DateTime(2026, 12, 12),
      );
      expect(phases.single.startDate, '2026-12-12');
    });
  });

  group('changeGoal', () {
    test('the first change keeps one phase when the goal was set today', () async {
      final AppState state = await _state();
      state.saveSettings(state.settings.copyWith(goal: 'lose'));
      state.changeGoal('build');
      expect(state.settings.goal, 'build');
      expect(state.settings.goalPhases, hasLength(1));
      expect(state.settings.goalPhases.single.goal, 'build');
      expect(
        state.settings.goalPhases.single.startDate,
        dateKeyOf(DateTime.now()),
      );
      expect(state.settings.goalPhases.single.inferred, isFalse);
    });

    test('a later change starts a new phase and keeps the old weights', () async {
      final AppState state = await _cut();
      state.changeGoal('build', at: DateTime(2026, 12, 1));

      expect(state.settings.goalPhases, hasLength(2));
      final List<GoalPhaseSpan> spans = goalPhaseSpans(
        state.weightsOldestFirst,
        state.goalPhases,
      );
      expect(
        spans.first.weights.map((WeightEntry e) => e.date).toList(),
        <String>['2026-10-01', '2026-11-02'],
      );
      expect(
        spans.last.weights.map((WeightEntry e) => e.date).toList(),
        <String>['2026-12-11'],
      );
      expect(spans.first.endDate, '2026-12-01');
      expect(spans.last.endDate, isNull);
      expect(spans.first.phase.goal, 'lose');
      expect(spans.last.phase.goal, 'build');
    });

    test('a weigh-in on the change day counts for the new phase', () async {
      final AppState state = await _cut();
      state.changeGoal('build', at: DateTime(2026, 12, 11));
      final List<GoalPhaseSpan> spans = goalPhaseSpans(
        state.weightsOldestFirst,
        state.goalPhases,
      );
      expect(
        spans.last.weights.map((WeightEntry e) => e.date).toList(),
        <String>['2026-12-11'],
      );
    });

    test('two changes on one day keep one phase for that day', () async {
      final AppState state = await _cut();
      state.changeGoal('build', at: DateTime(2026, 12, 12));
      state.changeGoal('recomp', at: DateTime(2026, 12, 12));
      expect(state.settings.goalPhases, hasLength(2));
      expect(state.settings.goalPhases.last.goal, 'recomp');
      expect(state.settings.goalPhases.last.startDate, '2026-12-12');
    });

    test('picking the goal you already have writes nothing', () async {
      final AppState state = await _cut();
      state.changeGoal('lose');
      expect(state.settings.goal, 'lose');
      expect(state.settings.goalPhases, isEmpty);
    });

    test('every phase of a years-long history is kept in order', () async {
      final AppState state = await _state();
      state.addWeightForDate('2024-01-05', 92, 'kg');
      state.changeGoal('lose', at: DateTime(2024, 9, 1));
      state.changeGoal('build', at: DateTime(2025, 3, 3));
      state.changeGoal('recomp', at: DateTime(2025, 11, 10));
      state.changeGoal('maintain', at: DateTime(2026, 6, 1));
      state.changeGoal('lose', at: DateTime(2026, 11, 20));

      expect(
        state.goalPhases.map((GoalPhase phase) => phase.goal).toList(),
        <String>['maintain', 'lose', 'build', 'recomp', 'maintain', 'lose'],
      );
      expect(
        state.goalPhases.map((GoalPhase phase) => phase.startDate).toList(),
        <String>[
          '2024-01-05',
          '2024-09-01',
          '2025-03-03',
          '2025-11-10',
          '2026-06-01',
          '2026-11-20',
        ],
      );
    });

    test('an unknown goal is ignored', () async {
      final AppState state = await _cut();
      state.changeGoal('shred');
      expect(state.settings.goal, 'lose');
      expect(state.settings.goalPhases, isEmpty);
    });
  });

  group('phase spans', () {
    test('a phase owns the days up to the next start and no more', () async {
      final AppState state = await _cut();
      state.changeGoal('build', at: DateTime(2026, 12, 1));
      final List<GoalPhaseSpan> spans = goalPhaseSpans(
        state.weightsOldestFirst,
        state.goalPhases,
      );
      expect(spans.first.weights, hasLength(2));
      expect(spans.first.isCurrent, isFalse);
      expect(spans.last.isCurrent, isTrue);
    });

    test('a break points at the first weigh-in of each later phase', () async {
      final AppState state = await _cut();
      state.changeGoal('build', at: DateTime(2026, 12, 1));
      final List<GoalPhaseSpan> spans = goalPhaseSpans(
        state.weightsOldestFirst,
        state.goalPhases,
      );
      final List<PhaseBreak> breaks = phaseBreaks(
        state.weightsOldestFirst,
        spans,
      );
      expect(breaks, hasLength(1));
      expect(breaks.single.weightIndex, 2);
      expect(breaks.single.label, 'BULK');
    });

    test('a later phase without a weigh-in has no break to draw', () async {
      final AppState state = await _cut();
      state.changeGoal('build', at: DateTime(2026, 12, 12));
      final List<GoalPhaseSpan> spans = goalPhaseSpans(
        state.weightsOldestFirst,
        state.goalPhases,
      );
      expect(phaseBreaks(state.weightsOldestFirst, spans), isEmpty);
    });
  });

  group('labels', () {
    test('a phase range names the goal and its own dates', () async {
      final AppState state = await _cut();
      state.changeGoal('build', at: DateTime(2026, 12, 1));
      final List<GoalPhaseSpan> spans = goalPhaseSpans(
        state.weightsOldestFirst,
        state.goalPhases,
      );
      expect(phaseRangeTitle(spans.first), 'CUT · OCT 1 – NOV 2, 2026');
      expect(phaseRangeTitle(spans.last), 'BULK · DEC 11');
      expect(phaseChipLabel(spans.last), 'BULK · DEC 01');
    });

    test('the trend words follow the numbers, not the goal', () {
      expect(
        progressSinceLabel(const <WeightEntry>[
          WeightEntry(id: 'a', date: '2026-12-01', weight: 79, unit: 'kg'),
          WeightEntry(id: 'b', date: '2026-12-11', weight: 77, unit: 'kg'),
        ]),
        'LOST SINCE DEC 01',
      );
      expect(
        progressSinceLabel(const <WeightEntry>[
          WeightEntry(id: 'c', date: '2026-12-01', weight: 77, unit: 'kg'),
          WeightEntry(id: 'd', date: '2026-12-11', weight: 79, unit: 'kg'),
        ]),
        'GAINED SINCE DEC 01',
      );
      expect(
        progressSinceLabel(const <WeightEntry>[
          WeightEntry(id: 'e', date: '2026-12-01', weight: 78, unit: 'kg'),
          WeightEntry(id: 'f', date: '2026-12-11', weight: 78, unit: 'kg'),
        ]),
        'HELD SINCE DEC 01',
      );
      expect(progressSinceLabel(const <WeightEntry>[]), 'SINCE YOU STARTED');
    });

    test('the meta line numbers the phase and marks a guessed start', () async {
      final AppState state = await _cut();
      state.changeGoal('build', at: DateTime(2026, 12, 1));
      final List<GoalPhaseSpan> spans = goalPhaseSpans(
        state.weightsOldestFirst,
        state.goalPhases,
      );
      expect(
        phaseMetaLabel(spans.first, 2),
        'PHASE 1 OF 2 · SINCE OCT 01 (EST.)',
      );
      expect(phaseMetaLabel(spans.last, 2), 'PHASE 2 OF 2 · STARTED DEC 01');
      expect(phaseSinceLabel(spans.last.phase), 'PHASE STARTED DEC 01');
    });
  });

  group('storage', () {
    test('every phase survives a reload', () async {
      final AppState state = await _cut();
      state.changeGoal('build', at: DateTime(2026, 12, 1));
      await state.persistNow();

      final AppState reloaded = await AppState.bootstrap();
      expect(reloaded.settings.goal, 'build');
      expect(reloaded.settings.goalPhases, hasLength(2));
      expect(reloaded.goalPhases.last.goal, 'build');
      expect(reloaded.goalPhases.last.startDate, '2026-12-01');
    });

    test('a backup carries every phase and restores them', () async {
      final AppState state = await _cut();
      state.changeGoal('build', at: DateTime(2026, 12, 1));
      final AppBackup backup = await state.buildBackup();
      expect(backup.settings.goalPhases, hasLength(2));

      final AppBackup copy = AppBackup.fromJson(backup.toJson());
      expect(
        copy.settings.goalPhases.map((GoalPhase phase) => phase.goal).toList(),
        <String>['lose', 'build'],
      );
    });

    test('an old profile with one goal still reads as one phase', () {
      final UserSettings old = UserSettings.fromJson(<String, dynamic>{
        'goal': 'build',
        'weightKg': 70,
      });
      final List<GoalPhase> phases = effectiveGoalPhases(
        old,
        const <WeightEntry>[],
        now: DateTime(2026, 12, 12),
      );
      expect(phases.single.goal, 'build');
      expect(phases.single.startDate, '2026-12-12');
    });
  });
}
