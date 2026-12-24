// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/util/muscles.dart';
import 'package:gymfi_flutter/util/training_stats.dart';

Exercise _exercise(
  String name, {
  int sets = 3,
  String reps = '10',
  double weight = 100,
  String unit = 'kg',
}) =>
    Exercise(
      id: name,
      name: name,
      sets: sets,
      reps: reps,
      weight: weight,
      unit: unit,
    );

WorkoutLog _log(String date, List<Exercise> exercises) => WorkoutLog(
      id: date,
      date: date,
      dayId: 'd1',
      dayTitle: 'Leg Day',
      exercises: exercises,
    );

void main() {
  group('volume', () {
    test('multiplies weight by sets and reps', () {
      expect(volumeKgOf(_exercise('Squat', sets: 4, reps: '8', weight: 100)), 3200);
    });

    test('reads the first number out of a rep range', () {
      expect(repsOf(_exercise('Squat', reps: '8-12')), 8);
      expect(repsOf(_exercise('Plank', reps: 'AMRAP')), 0);
    });

    test('converts pounds to kilograms before adding up', () {
      final double kg = volumeKgOf(_exercise('Squat', unit: 'lbs', weight: 100));
      expect(kg, closeTo(3 * 10 * 45.359237, 0.001));
    });

    test('only counts logs inside the range', () {
      final List<WorkoutLog> logs = <WorkoutLog>[
        _log('2026-12-01', <Exercise>[_exercise('Squat')]),
        _log('2026-12-08', <Exercise>[_exercise('Squat')]),
      ];
      expect(
        volumeKgBetween(logs, DateTime(2026, 12, 7), DateTime(2026, 12, 8)),
        3000,
      );
      expect(
        setsBetween(logs, DateTime(2026, 12, 7), DateTime(2026, 12, 8)),
        3,
      );
    });
  });

  group('personal records', () {
    test('counts an exercise that beat an earlier session', () {
      final List<WorkoutLog> logs = <WorkoutLog>[
        _log('2026-12-01', <Exercise>[_exercise('Squat', weight: 100)]),
        _log('2026-12-08', <Exercise>[_exercise('Squat', weight: 110)]),
      ];
      expect(prsBetween(logs, DateTime(2026, 12, 7), DateTime(2026, 12, 8)), 1);
    });

    test('does not count a repeated weight', () {
      final List<WorkoutLog> logs = <WorkoutLog>[
        _log('2026-12-01', <Exercise>[_exercise('Squat', weight: 100)]),
        _log('2026-12-08', <Exercise>[_exercise('Squat', weight: 100)]),
      ];
      expect(prsBetween(logs, DateTime(2026, 12, 7), DateTime(2026, 12, 8)), 0);
    });

    test('a first ever lift is not a PR', () {
      final List<WorkoutLog> logs = <WorkoutLog>[
        _log('2026-12-08', <Exercise>[_exercise('Squat', weight: 100)]),
      ];
      expect(prsBetween(logs, DateTime(2026, 12, 7), DateTime(2026, 12, 8)), 0);
    });
  });

  group('streak', () {
    final DateTime today = DateTime(2026, 12, 8);

    test('counts consecutive logged and marked days', () {
      final List<WorkoutLog> logs = <WorkoutLog>[
        _log('2026-12-08', <Exercise>[]),
        _log('2026-12-07', <Exercise>[]),
      ];
      final Map<String, String> marks = <String, String>{'2026-12-06': 'trained'};
      expect(streakDays(logs, marks, today), 3);
    });

    test('tolerates today still being empty', () {
      final List<WorkoutLog> logs = <WorkoutLog>[
        _log('2026-12-07', <Exercise>[]),
        _log('2026-12-06', <Exercise>[]),
      ];
      expect(streakDays(logs, <String, String>{}, today), 2);
    });

    test('rest and sick marks break the chain', () {
      final List<WorkoutLog> logs = <WorkoutLog>[
        _log('2026-12-08', <Exercise>[]),
        _log('2026-12-06', <Exercise>[]),
      ];
      final Map<String, String> marks = <String, String>{'2026-12-07': 'rest'};
      expect(streakDays(logs, marks, today), 1);
    });
  });

  group('activity grid', () {
    test('maps set counts to four heat levels', () {
      expect(activityLevel(0), 0);
      expect(activityLevel(4), 1);
      expect(activityLevel(10), 2);
      expect(activityLevel(16), 3);
      expect(activityLevel(24), 4);
    });

    test('groups sets by date', () {
      final Map<String, int> sets = setsByDate(<WorkoutLog>[
        _log('2026-12-08', <Exercise>[_exercise('A', sets: 3), _exercise('B', sets: 4)]),
      ]);
      expect(sets['2026-12-08'], 7);
    });
  });

  group('history helpers', () {
    test('groups a month and totals one session', () {
      final List<WorkoutLog> logs = <WorkoutLog>[
        _log('2026-12-08', <Exercise>[_exercise('A', sets: 3), _exercise('B', sets: 4)]),
        _log('2026-11-30', <Exercise>[_exercise('C')]),
      ];
      final List<WorkoutLog> december = logsInMonth(logs, DateTime(2026, 12, 20));
      expect(december.length, 1);
      expect(december.first.date, '2026-12-08');
      expect(sessionSets(december.first), 7);
      expect(sessionVolumeKg(december.first), 7000);
    });

    test('formats estimated minutes', () {
      expect(minutesLabel(45), '45 min');
      expect(minutesLabel(120), '2h');
      expect(minutesLabel(135), '2h 15m');
    });
  });

  group('muscle targets', () {
    const WorkoutSplit split = WorkoutSplit(
      name: 'Push',
      days: <WorkoutDay>[
        WorkoutDay(
          id: 'p',
          title: 'Push Day',
          exercises: <Exercise>[
            Exercise(
              id: 'e',
              name: 'Close-Grip Bench Press',
              sets: 4,
              reps: '8',
              weight: 60,
              unit: 'kg',
            ),
          ],
        ),
      ],
    );

    test('reads the planned sets out of the split', () {
      final Map<String, double> plan = plannedMuscleSets(split);
      expect(plan['chest'], 4);
      expect(plan['triceps'], 2);
    });

    test('scales the plan to the window and fills in unplanned muscles', () {
      expect(muscleTargets(split, 7)['chest'], 4);
      expect(muscleTargets(split, 30)['chest'], closeTo(4 * 30 / 7, 0.001));
      expect(muscleTargets(split, 7)['calves'], 6);
    });
  });

  group('muscles', () {
    test('reads the primary and secondary movers from the name', () {
      expect(musclesForExercise('Close-Grip Bench Press'), <String>['chest', 'triceps']);
      expect(musclesForExercise('Leg Press'), <String>['quads']);
      expect(musclesForExercise('Romanian Deadlift'), <String>['back', 'hamstrings']);
      expect(musclesForExercise('Mystery Machine'), isEmpty);
    });

    test('gives the primary all sets and secondaries half', () {
      final Map<String, double> sets = muscleSetsBetween(
        <WorkoutLog>[
          _log('2026-12-08', <Exercise>[_exercise('Close-Grip Bench Press', sets: 4)]),
        ],
        DateTime(2026, 12, 8),
        DateTime(2026, 12, 8),
      );
      expect(sets['chest'], 4);
      expect(sets['triceps'], 2);
    });

    test('heat scales against the weekly target and the window', () {
      expect(muscleHeat('chest', 5, 7), 0.5);
      expect(muscleHeat('chest', 30, 7), 1);
      expect(muscleHeat('chest', 0, 30), 0);
    });
  });
}
