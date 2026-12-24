// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/strength/agefactor.dart';

void main() {
  group('age factor', () {
    test('22 and 35 are the flat range', () {
      expect(strengthAgeFactor(22), 1.0);
      expect(strengthAgeFactor(28), 1.0);
      expect(strengthAgeFactor(35), 1.0);
    });

    test('under 22 loses 2% per year with a 0.80 floor', () {
      expect(strengthAgeFactor(21), closeTo(0.98, 0.0001));
      expect(strengthAgeFactor(20), closeTo(0.96, 0.0001));
      expect(strengthAgeFactor(13), closeTo(0.82, 0.0001));
      expect(strengthAgeFactor(10), closeTo(0.80, 0.0001));
      expect(strengthAgeFactor(1), 0.80);
    });

    test('over 35 loses 0.9% per year with a 0.60 floor', () {
      expect(strengthAgeFactor(36), closeTo(0.991, 0.0001));
      expect(strengthAgeFactor(45), closeTo(0.91, 0.0001));
      expect(strengthAgeFactor(80), closeTo(0.60, 0.0001));
      expect(strengthAgeFactor(100), 0.60);
    });

    test('never returns more than 1.0', () {
      for (int age = 1; age <= 120; age++) {
        expect(strengthAgeFactor(age), lessThanOrEqualTo(1.0));
      }
    });
  });
}
