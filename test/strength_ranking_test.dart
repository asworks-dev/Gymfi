// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/models/manual_lift.dart';
import 'package:gymfi_flutter/models/user_settings.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/strength/profile_adapter.dart';
import 'package:gymfi_flutter/strength/ranking.dart';
import 'package:gymfi_flutter/strength/standards.dart';

const StrengthProfile _male = StrengthProfile(
  sex: 'male',
  age: 25,
  heightCm: 178,
  weightKg: 80,
  issues: <String>[],
);

Exercise _bench({double weight = 100, String reps = '5', String unit = 'kg'}) =>
    Exercise(
      id: 'e',
      name: 'Barbell Bench Press',
      sets: 3,
      reps: reps,
      weight: weight,
      unit: unit,
    );

WorkoutLog _log(List<Exercise> exercises, {String date = '2026-12-01'}) =>
    WorkoutLog(
      id: date,
      date: date,
      dayId: 'push',
      dayTitle: 'Push Day',
      exercises: exercises,
    );

void main() {
  group('tier placement', () {
    test('tier boundaries and sub-levels', () {
      final TierPlacement zero = placementFor(0);
      expect(zero.tier.label, 'Untrained');
      expect(zero.subLevelLabel, 'III');
      expect(zero.progress, 0);

      expect(placementFor(39.99).tier.label, 'Untrained');
      expect(placementFor(39.99).subLevelLabel, 'I');
      expect(placementFor(40).tier.label, 'Novice');
      expect(placementFor(40).subLevelLabel, 'III');
      expect(placementFor(100).tier.label, 'Proficient');
      expect(placementFor(130).tier.label, 'Advanced');
      expect(placementFor(165).tier.label, 'Elite');
      expect(placementFor(205).tier.label, 'World Class');
      expect(placementFor(250).tier.label, 'Olympian');
    });

    test('usual reps come from the most common entry, not the best set', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[_bench(weight: 100)], date: '2026-12-09'),
          _log(<Exercise>[_bench(weight: 90)], date: '2026-12-08'),
          _log(<Exercise>[_bench(weight: 80, reps: '3')], date: '2026-12-07'),
        ],
        manualLifts: const <ManualLift>[],
      );
      expect(report.muscleById('chest').lift.usualReps, 5);
      expect(report.muscleById('chest').nextWeightKg, greaterThan(0));
    });

    test('the top tier also has three sub-levels', () {
      expect(placementFor(250).label, 'Olympian III');
      expect(placementFor(250).nextStepLabel, 'Olympian II');
      expect(placementFor(265).label, 'Olympian II');
      expect(placementFor(265).nextStepLabel, 'Olympian I');
      expect(placementFor(280).label, 'Olympian I');
      expect(placementFor(280).nextStepIndex, isNull);
      expect(placementFor(400).nextStepIndex, isNull);
    });

    test('example index is Proficient II and close to Advanced', () {
      final TierPlacement placement = placementFor(116.7);
      expect(placement.tier.label, 'Proficient');
      expect(placement.subLevelLabel, 'II');
      expect(placement.progress, closeTo(16.7 / 30, 0.001));
      expect(placement.nextTier?.label, 'Advanced');
      expect(placement.nextStepIndex, closeTo(120, 0.001));
      expect(placement.nextStepLabel, 'Proficient I');
    });

    test('invalid indexes fall back to zero instead of throwing', () {
      expect(placementFor(double.nan).tier.label, 'Untrained');
      expect(placementFor(double.infinity).tier.label, 'Untrained');
      expect(placementFor(-5).index, 0);
      expect(placementFor(1000).tier.label, 'Olympian');
      expect(placementFor(1000).progress, 1);
    });
  });

  group('lift matching', () {
    test('library and free-text names reach their standard', () {
      expect(liftForExerciseName('Barbell Bench Press')?.id, 'bench_press');
      expect(liftForExerciseName('Bench Press')?.id, 'bench_press');
      expect(liftForExerciseName('bench  press')?.id, 'bench_press');
      expect(liftForExerciseName('Barbell Back Squat')?.id, 'back_squat');
      expect(liftForExerciseName('Barbell Curl')?.id, 'barbell_curl');
      expect(liftForExerciseName('Cable Pushdown')?.id, 'triceps_pushdown');
      expect(liftForExerciseName('Hip Thrust')?.id, 'hip_thrust');
      expect(liftForExerciseName('Cable Kneeling Crunch')?.id, 'cable_crunch');
    });

    test('a different equipment standard is not borrowed', () {
      expect(liftForExerciseName('Dumbbell Bench Press'), isNull);
      expect(liftForExerciseName('Smith Bench Press'), isNull);
      expect(liftForExerciseName('Front Squat'), isNull);
      expect(liftForExerciseName('Romanian Deadlift'), isNull);
    });
  });

  group('muscle and overall aggregation', () {
    test('a bench log ranks chest and leaves the other muscles at zero', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[_bench()]),
        ],
        manualLifts: const <ManualLift>[],
      );
      final MuscleStrength chest = report.muscleById('chest');
      expect(chest.index, closeTo(117, 0.5));
      expect(chest.placement.label, 'Proficient II');
      expect(chest.lift.sessions, 1);
      expect(chest.nextRankLabel, 'Proficient I');
      expect(chest.nextWeightKg, greaterThan(100));
      for (final MuscleStrength muscle in report.muscles) {
        if (muscle.muscleId == 'chest') continue;
        expect(muscle.index, 0, reason: muscle.muscleId);
        expect(muscle.placement.tier.label, 'Untrained');
      }
      expect(report.muscles, hasLength(kRankedMuscleIds.length));
      expect(report.overallIndex, closeTo(117 / kRankedMuscleIds.length, 1));
      expect(report.overall.tier.label, 'Untrained');
    });

    test('the forearms borrow part of the bicep and tricep work', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[
            Exercise(
              id: 'c1',
              name: 'Barbell Curl',
              sets: 3,
              reps: '8',
              weight: 45,
              unit: 'kg',
            ),
            Exercise(
              id: 'c2',
              name: 'Triceps Pushdown',
              sets: 3,
              reps: '10',
              weight: 70,
              unit: 'kg',
            ),
          ]),
        ],
        manualLifts: const <ManualLift>[],
      );
      final MuscleStrength biceps = report.muscleById('biceps');
      final MuscleStrength forearm = report.muscleById('forearm');
      expect(biceps.index, greaterThan(0));
      // 70% of the curl index, above the tricep share.
      expect(forearm.index, closeTo(biceps.index * 0.70, 0.01));
      expect(forearm.fromCarry, isTrue);
      expect(forearm.placement.tier.label, isNot('Untrained'));
      // No direct wrist work, so the lift itself is empty.
      expect(forearm.lift.hasData, isFalse);
      expect(forearm.lift.standard.id, 'wrist_curl');
    });

    test('a direct wrist curl outranks the borrowed strength', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[
            Exercise(
              id: 'c1',
              name: 'Barbell Curl',
              sets: 3,
              reps: '8',
              weight: 45,
              unit: 'kg',
            ),
            Exercise(
              id: 'w1',
              name: 'Barbell Wrist Curl',
              sets: 3,
              reps: '10',
              weight: 60,
              unit: 'kg',
            ),
          ]),
        ],
        manualLifts: const <ManualLift>[],
      );
      final MuscleStrength forearm = report.muscleById('forearm');
      expect(forearm.lift.hasData, isTrue);
      expect(forearm.index, closeTo(forearm.lift.bestIndex, 0.001));
      expect(forearm.fromCarry, isFalse);
      expect(
        forearm.index,
        greaterThan(report.muscleById('biceps').index * 0.7),
      );
    });

    test('a lift that spares the grip leaves the forearms at zero', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[_bench()]),
        ],
        manualLifts: const <ManualLift>[],
      );
      expect(report.muscleById('forearm').index, 0);
      expect(report.muscleById('forearm').fromCarry, isFalse);
    });

    test('the best index wins, not the heaviest weight', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[_bench(weight: 120, reps: '1')], date: '2026-12-02'),
          _log(<Exercise>[_bench(weight: 100, reps: '8')], date: '2026-12-03'),
        ],
        manualLifts: const <ManualLift>[],
      );
      final MuscleStrength chest = report.muscleById('chest');
      // 100 x 8 estimates 126.7, above 120 x 1.
      expect(chest.lift.bestWeightKg, 100);
      expect(chest.lift.bestReps, 8);
      expect(chest.lift.sessions, 2);
      expect(chest.index, closeTo(126.67, 0.1));
    });

    test('pounds in history are converted to kilograms', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[_bench(weight: 220.46, reps: '5', unit: 'lbs')]),
        ],
        manualLifts: const <ManualLift>[],
      );
      expect(report.muscleById('chest').lift.bestWeightKg, closeTo(100, 0.1));
    });

    test('manual entries count even when no session logged the lift', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: const <WorkoutLog>[],
        manualLifts: const <ManualLift>[
          ManualLift(
            id: 'm1',
            liftId: 'back_squat',
            weightKg: 140,
            reps: 5,
            date: '2026-12-04',
          ),
        ],
      );
      final MuscleStrength quads = report.muscleById('quads');
      expect(quads.hasData, isTrue);
      expect(quads.lift.manualCount, 1);
      expect(quads.lift.sessions, 0);
      expect(quads.lift.bestDate, '2026-12-04');
      expect(quads.placement.tier.label, 'Proficient');
    });

    test(
      'a second shoulder lift moves the muscle, not only the first standard',
      () {
        final StrengthReport report = buildStrengthReport(
          profile: _male,
          logs: <WorkoutLog>[
            _log(<Exercise>[
              const Exercise(
                id: 'lateral',
                name: 'Dumbbell Lateral Raise',
                sets: 1,
                reps: '15',
                weight: 16,
                unit: 'kg',
              ),
            ]),
          ],
          manualLifts: const <ManualLift>[],
        );
        final MuscleStrength shoulders = report.muscleById('shoulders');
        expect(shoulders.lift.standard.id, 'lateral_raise');
        expect(shoulders.index, greaterThan(0));
      },
    );

    test('the best of every muscle standard sets the rank', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[
            const Exercise(
              id: 'press',
              name: 'Overhead Press',
              sets: 1,
              reps: '5',
              weight: 40,
              unit: 'kg',
            ),
            const Exercise(
              id: 'lateral',
              name: 'Dumbbell Lateral Raise',
              sets: 1,
              reps: '15',
              weight: 16,
              unit: 'kg',
            ),
          ]),
        ],
        manualLifts: const <ManualLift>[],
      );
      final MuscleStrength shoulders = report.muscleById('shoulders');
      expect(shoulders.lift.standard.id, 'lateral_raise');
      expect(
        shoulders.index,
        greaterThan(
          report.lifts
              .firstWhere(
                (LiftStrength lift) => lift.standard.id == 'overhead_press',
              )
              .bestIndex,
        ),
      );
    });

    test('a manual entry beats a weaker logged lift', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[_bench(weight: 80, reps: '5')]),
        ],
        manualLifts: const <ManualLift>[
          ManualLift(
            id: 'm1',
            liftId: 'bench_press',
            weightKg: 110,
            reps: 3,
            date: '2026-12-05',
          ),
        ],
      );
      final MuscleStrength chest = report.muscleById('chest');
      expect(chest.lift.bestWeightKg, 110);
      expect(chest.lift.bestReps, 3);
      expect(chest.lift.manualCount, 1);
      expect(chest.lift.sessions, 1);
    });

    test('the overall index is the mean of every muscle', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[
            _bench(),
            const Exercise(
              id: 's',
              name: 'Barbell Deadlift',
              sets: 1,
              reps: '1',
              weight: 170,
              unit: 'kg',
            ),
          ]),
        ],
        manualLifts: const <ManualLift>[],
      );
      final double sum = report.muscles.fold<double>(
        0,
        (double total, MuscleStrength m) => total + m.index,
      );
      expect(report.overallIndex, closeTo(sum / report.muscles.length, 0.001));
      expect(report.muscleById('hamstrings').index, greaterThan(100));
    });
  });

  group('R33 P05: a saved set reaches the rank', () {
    test('55 kg x 8 uses the set the user logged, not a guess', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[_bench(weight: 55, reps: '8')], date: '2026-12-13'),
        ],
        manualLifts: const <ManualLift>[],
      );
      final MuscleStrength chest = report.muscleById('chest');
      expect(chest.lift.bestWeightKg, 55);
      expect(chest.lift.bestReps, 8);
      expect(chest.lift.bestOneRepMaxKg, closeTo(55 * (1 + 8 / 30), 0.001));
      expect(chest.lift.sessions, 1);
      expect(chest.lift.bestDate, '2026-12-13');
      expect(chest.index, greaterThan(0));
      expect(chest.placement.label, 'Novice I');
      expect(chest.nextWeightKg, greaterThan(55));
    });

    test('a stronger later set replaces the earlier one', () {
      final StrengthReport first = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[_bench(weight: 55, reps: '8')]),
        ],
        manualLifts: const <ManualLift>[],
      );
      final StrengthReport second = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[_bench(weight: 55, reps: '8')]),
          _log(<Exercise>[_bench(weight: 80, reps: '5')], date: '2026-12-14'),
        ],
        manualLifts: const <ManualLift>[],
      );
      expect(second.muscleById('chest').lift.bestWeightKg, 80);
      expect(second.muscleById('chest').lift.sessions, 2);
      expect(
        second.muscleById('chest').index,
        greaterThan(first.muscleById('chest').index),
      );
    });

    test('a weaker later set stays in history and does not move the best', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[_bench(weight: 80, reps: '5')]),
          _log(<Exercise>[_bench(weight: 55, reps: '8')], date: '2026-12-14'),
        ],
        manualLifts: const <ManualLift>[],
      );
      final MuscleStrength chest = report.muscleById('chest');
      expect(chest.lift.bestWeightKg, 80);
      expect(chest.lift.bestReps, 5);
      expect(chest.lift.sessions, 2);
    });

    test('several sets of one exercise keep only the best set', () {
      // The same bench session: 60 x 8, 65 x 8 and 70 x 5. The engine must
      // take the best set, not the last set, the heaviest weight or the sum.
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[
            const Exercise(
              id: 'bench-many',
              name: 'Barbell Bench Press',
              sets: 3,
              reps: '5',
              weight: 60,
              unit: 'kg',
              performedSets: <PerformedSet>[
                PerformedSet(weight: 60, reps: 8),
                PerformedSet(weight: 65, reps: 8),
                PerformedSet(weight: 70, reps: 5),
              ],
            ),
          ]),
        ],
        manualLifts: const <ManualLift>[],
      );
      final MuscleStrength chest = report.muscleById('chest');
      // 65 x 8 estimates 82.33 kg, above 70 x 5 (81.67) and 60 x 8 (76).
      expect(chest.lift.bestWeightKg, 65);
      expect(chest.lift.bestReps, 8);
      expect(chest.lift.bestOneRepMaxKg, closeTo(65 * (1 + 8 / 30), 0.001));
      expect(chest.lift.sessions, 1);
    });

    test('10 kg x 12 and 55 kg x 8 on the same lift keep the better set', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[_bench(weight: 10, reps: '12')]),
          _log(<Exercise>[_bench(weight: 55, reps: '8')], date: '2026-12-14'),
        ],
        manualLifts: const <ManualLift>[],
      );
      final MuscleStrength chest = report.muscleById('chest');
      expect(chest.lift.bestWeightKg, 55);
      expect(chest.lift.bestReps, 8);
      expect(chest.lift.sessions, 2);
    });

    test('200 kg x 8 reaches Olympian and keeps the lift', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: <WorkoutLog>[
          _log(<Exercise>[_bench(weight: 200, reps: '8')]),
        ],
        manualLifts: const <ManualLift>[],
      );
      final MuscleStrength chest = report.muscleById('chest');
      expect(chest.lift.bestWeightKg, 200);
      expect(chest.placement.tier.label, 'Olympian');
    });

    test('10, 12, 100 and 999 reps are accepted and ranked', () {
      for (final String reps in <String>['10', '12', '100', '999']) {
        final StrengthReport report = buildStrengthReport(
          profile: _male,
          logs: <WorkoutLog>[
            _log(<Exercise>[_bench(weight: 100, reps: reps)]),
          ],
          manualLifts: const <ManualLift>[],
        );
        final MuscleStrength chest = report.muscleById('chest');
        expect(chest.lift.hasData, isTrue, reason: reps);
        expect(chest.lift.bestReps, int.parse(reps), reason: reps);
        expect(chest.index, greaterThan(0), reason: reps);
        // The one-rep-max formula caps at 10 reps, so 100 and 999 do not
        // invent an impossible estimate.
        expect(
          chest.lift.bestOneRepMaxKg,
          closeTo(100 * (1 + kRepsCap / 30), 0.001),
          reason: reps,
        );
      }
    });
  });

  group('edge cases', () {
    test('empty history is Untrained, not an error', () {
      final StrengthReport report = buildStrengthReport(
        profile: _male,
        logs: const <WorkoutLog>[],
        manualLifts: const <ManualLift>[],
      );
      expect(report.overallIndex, 0);
      expect(report.overall.label, 'Untrained III');
      expect(report.lifts, hasLength(kLiftStandards.length));
      expect(report.lifts.every((LiftStrength lift) => !lift.hasData), isTrue);
      expect(report.muscleById('chest').nextWeightKg, greaterThan(0));
    });

    test('invalid profile returns zeroes without dividing by zero', () {
      const StrengthProfile invalid = StrengthProfile(
        sex: 'male',
        age: 0,
        heightCm: 0,
        weightKg: 0,
        issues: <String>['age', 'height', 'bodyweight'],
      );
      final StrengthReport report = buildStrengthReport(
        profile: invalid,
        logs: <WorkoutLog>[
          _log(<Exercise>[_bench()]),
        ],
        manualLifts: const <ManualLift>[],
      );
      expect(report.hasValidProfile, isFalse);
      expect(report.frame.capacityKg, 0);
      expect(report.ageFactor, 0);
      expect(report.overallIndex, 0);
      expect(report.muscleById('chest').index, 0);
      expect(report.muscleById('chest').nextWeightKg, 0);
    });

    test('profile adapter reports missing and out-of-range fields', () {
      final StrengthProfile valid = strengthProfileFrom(const UserSettings());
      expect(valid.isValid, isTrue);
      final StrengthProfile broken = strengthProfileFrom(
        const UserSettings(sex: 'other', age: 140, heightCm: 20, weightKg: 5),
      );
      expect(broken.isValid, isFalse);
      expect(
        broken.issues,
        containsAll(<String>['sex', 'age', 'height', 'bodyweight']),
      );
    });
  });
}
