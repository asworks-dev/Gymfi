// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:math' as math;

/// Age adjustment for strength capacity.
///
/// Full capacity between 22 and 35. Younger lifters ramp up at 2% per year
/// below 22 (floor 0.80). Older lifters lose 0.9% per year over 35
/// (floor 0.60). Out-of-range ages are clamped by the profile adapter before
/// they get here; the guard keeps the function defined for any input.
double strengthAgeFactor(int age) {
  if (age >= 22 && age <= 35) return 1.0;
  if (age < 22) {
    if (age <= 0) return 0.80;
    return math.max(0.80, 1 - 0.02 * (22 - age));
  }
  return math.max(0.60, 1 - 0.009 * (age - 35));
}
