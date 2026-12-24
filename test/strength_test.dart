// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/strength/frame.dart';
import 'package:gymfi_flutter/strength/standards.dart';
import 'package:gymfi_flutter/strength/strength.dart';

void main() {
  final LiftStandard bench =
      kLiftStandards.firstWhere((LiftStandard l) => l.id == 'bench_press');

  group('estimated 1RM', () {
    test('Epley with reps capped at 10', () {
      expect(estimateOneRepMaxKg(weightKg: 100, reps: 5), closeTo(116.67, 0.01));
      expect(
        estimateOneRepMaxKg(weightKg: 100, reps: 10),
        estimateOneRepMaxKg(weightKg: 100, reps: 30),
      );
      expect(estimateOneRepMaxKg(weightKg: 100, reps: 10), closeTo(133.33, 0.01));
    });

    test('empty sets have no estimate', () {
      expect(estimateOneRepMaxKg(weightKg: 0, reps: 5), 0);
      expect(estimateOneRepMaxKg(weightKg: -10, reps: 5), 0);
      expect(estimateOneRepMaxKg(weightKg: 100, reps: 0), 0);
    });
  });

  group('worked example', () {
    test('male 80 kg, 178 cm, age 25, bench 100 x 5', () {
      final FrameEstimate frame =
          frameEstimate(sex: 'male', weightKg: 80, heightCm: 178);
      final double oneRepMax = estimateOneRepMaxKg(weightKg: 100, reps: 5);
      final double score = strengthScore(
        oneRepMaxKg: oneRepMax,
        capacityKg: frame.capacityKg,
        ageFactor: 1,
      );
      final double reference = referenceScore(lift: bench, sex: 'male');
      final double index = strengthIndex(
        oneRepMaxKg: oneRepMax,
        lift: bench,
        sex: 'male',
        capacityKg: frame.capacityKg,
        ageFactor: 1,
      );

      expect(frame.leanMassKg, closeTo(60.9, 0.05));
      expect(frame.capacityKg, closeTo(15.7, 0.05));
      expect(oneRepMax, closeTo(116.7, 0.1));
      expect(score, closeTo(7.43, 0.01));
      expect(reference, closeTo(6.37, 0.01));
      expect(index, closeTo(117, 0.5));
    });
  });

  group('guards', () {
    test('zero capacity or age returns a zero score, never a crash', () {
      expect(
        strengthScore(oneRepMaxKg: 100, capacityKg: 0, ageFactor: 1),
        0,
      );
      expect(
        strengthScore(oneRepMaxKg: 100, capacityKg: 15, ageFactor: 0),
        0,
      );
      expect(
        strengthIndex(
          oneRepMaxKg: 100,
          lift: bench,
          sex: 'male',
          capacityKg: 0,
          ageFactor: 1,
        ),
        0,
      );
    });

    test('female reference score uses the female frame', () {
      final double female = referenceScore(lift: bench, sex: 'female');
      expect(female, closeTo(50 / 12.79, 0.02));
    });
  });

  group('inverse weight', () {
    test('the weight for an index scores back to that index', () {
      final FrameEstimate frame =
          frameEstimate(sex: 'male', weightKg: 80, heightCm: 178);
      final double weight = weightForIndex(
        targetIndex: 130,
        lift: bench,
        sex: 'male',
        capacityKg: frame.capacityKg,
        ageFactor: 1,
        reps: 5,
      );
      expect(weight, greaterThan(100));
      final double index = strengthIndex(
        oneRepMaxKg: estimateOneRepMaxKg(weightKg: weight, reps: 5),
        lift: bench,
        sex: 'male',
        capacityKg: frame.capacityKg,
        ageFactor: 1,
      );
      expect(index, closeTo(130, 0.1));
    });

    test('zero or invalid targets return zero', () {
      final FrameEstimate frame =
          frameEstimate(sex: 'male', weightKg: 80, heightCm: 178);
      expect(
        weightForIndex(
          targetIndex: 0,
          lift: bench,
          sex: 'male',
          capacityKg: frame.capacityKg,
          ageFactor: 1,
          reps: 5,
        ),
        0,
      );
      expect(
        weightForIndex(
          targetIndex: 100,
          lift: bench,
          sex: 'male',
          capacityKg: 0,
          ageFactor: 1,
          reps: 5,
        ),
        0,
      );
    });
  });
}
