// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'frame.dart';
import 'standards.dart';

/// Estimated 1RM from one set (Epley), with reps capped at 10.
///
/// A zero or negative weight and a set with no reps have no estimate, so they
/// return 0 instead of a misleading number.
double estimateOneRepMaxKg({required double weightKg, required int reps}) {
  if (weightKg <= 0 || reps <= 0) return 0;
  final int capped = reps > kRepsCap ? kRepsCap : reps;
  return weightKg * (1 + capped / 30);
}

/// Strength score: 1RM relative to frame capacity and age.
double strengthScore({
  required double oneRepMaxKg,
  required double capacityKg,
  required double ageFactor,
}) {
  if (oneRepMaxKg <= 0 || capacityKg <= 0 || ageFactor <= 0) return 0;
  return oneRepMaxKg / (capacityKg * ageFactor);
}

/// Proficient 1RM at the reference frame, divided by that frame's capacity.
double referenceScore({required LiftStandard lift, required String sex}) {
  final double capacity = referenceFrameCapacity(sex);
  if (capacity <= 0) return 0;
  return lift.proficientKg(sex) / capacity;
}

/// Index that makes 100 the Proficient 1RM for this lift, sex, frame and age.
double strengthIndex({
  required double oneRepMaxKg,
  required LiftStandard lift,
  required String sex,
  required double capacityKg,
  required double ageFactor,
}) {
  final double reference = referenceScore(lift: lift, sex: sex);
  if (reference <= 0) return 0;
  final double score = strengthScore(
    oneRepMaxKg: oneRepMaxKg,
    capacityKg: capacityKg,
    ageFactor: ageFactor,
  );
  if (score <= 0) return 0;
  return 100 * score / reference;
}

/// Inverts the index formula: the weight to lift for [targetIndex] reps
/// [reps] at the user's own frame, age and sex.
double weightForIndex({
  required double targetIndex,
  required LiftStandard lift,
  required String sex,
  required double capacityKg,
  required double ageFactor,
  required int reps,
}) {
  final double reference = referenceScore(lift: lift, sex: sex);
  if (targetIndex <= 0 || reference <= 0 || capacityKg <= 0 || ageFactor <= 0) {
    return 0;
  }
  final double score = targetIndex * reference / 100;
  final double targetOneRepMax = score * capacityKg * ageFactor;
  final int capped = reps <= 0 ? 1 : (reps > kRepsCap ? kRepsCap : reps);
  return targetOneRepMax / (1 + capped / 30);
}
