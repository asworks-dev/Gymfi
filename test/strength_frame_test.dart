// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/strength/frame.dart';

void main() {
  group('lean mass (Boer)', () {
    test('male 80 kg / 178 cm matches the worked example', () {
      final double lean = leanMassKg(sex: 'male', weightKg: 80, heightCm: 178);
      expect(lean, closeTo(60.9, 0.05));
    });

    test('female 60 kg / 165 cm uses the female coefficients', () {
      final double lean = leanMassKg(sex: 'female', weightKg: 60, heightCm: 165);
      expect(lean, closeTo(44.87, 0.05));
    });

    test('lean mass stays between 30% and 95% of bodyweight', () {
      expect(
        leanMassKg(sex: 'male', weightKg: 30, heightCm: 250),
        closeTo(30 * 0.95, 0.001),
      );
      expect(
        leanMassKg(sex: 'female', weightKg: 100, heightCm: 100),
        closeTo(100 * 0.30, 0.001),
      );
    });

    test('impossible bodies return zero', () {
      expect(leanMassKg(sex: 'male', weightKg: 0, heightCm: 178), 0);
      expect(leanMassKg(sex: 'female', weightKg: 60, heightCm: 0), 0);
      expect(frameCapacityKg(0), 0);
      expect(frameCapacityKg(-4), 0);
    });
  });

  group('frame capacity', () {
    test('uses lean ^ 0.67', () {
      expect(frameCapacityKg(60.886), closeTo(15.69, 0.02));
      expect(frameCapacityKg(44.865), closeTo(12.79, 0.02));
    });

    test('reference frames are the documented ones', () {
      expect(referenceFrameCapacity('male'), closeTo(15.69, 0.02));
      expect(referenceFrameCapacity('female'), closeTo(12.79, 0.02));
    });

    test('frame estimate carries both values and a valid flag', () {
      final FrameEstimate frame =
          frameEstimate(sex: 'male', weightKg: 80, heightCm: 178);
      expect(frame.isValid, isTrue);
      expect(frame.leanMassKg, closeTo(60.9, 0.05));
      expect(frame.capacityKg, closeTo(15.7, 0.05));
      expect(
        frameEstimate(sex: 'male', weightKg: 0, heightCm: 0).isValid,
        isFalse,
      );
    });
  });
}
