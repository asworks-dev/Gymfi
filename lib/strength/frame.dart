// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:math' as math;

import 'standards.dart';

/// Lean mass and the frame capacity it produces.
///
/// Capacity is the scaling denominator for every strength score: a heavier
/// frame is expected to move more weight, so the same lift scores lower.
class FrameEstimate {
  const FrameEstimate({required this.leanMassKg, required this.capacityKg});

  final double leanMassKg;
  final double capacityKg;

  bool get isValid => leanMassKg > 0 && capacityKg > 0;
}

/// Boer lean-body-mass estimate. Returns 0 for impossible inputs so the score
/// can never divide by a zero or negative capacity.
double leanMassKg({
  required String sex,
  required double weightKg,
  required double heightCm,
}) {
  if (weightKg <= 0 || heightCm <= 0) return 0;
  final double raw = sex == 'female'
      ? 0.252 * weightKg + 0.473 * heightCm - 48.3
      : 0.407 * weightKg + 0.267 * heightCm - 19.2;
  final double low = weightKg * kMinLeanRatio;
  final double high = weightKg * kMaxLeanRatio;
  return raw.clamp(low, high).toDouble();
}

/// Capacity from lean mass: `lean ^ 0.67`.
double frameCapacityKg(double leanKg) =>
    leanKg <= 0 ? 0 : math.pow(leanKg, 0.67).toDouble();

FrameEstimate frameEstimate({
  required String sex,
  required double weightKg,
  required double heightCm,
}) {
  final double lean = leanMassKg(sex: sex, weightKg: weightKg, heightCm: heightCm);
  return FrameEstimate(leanMassKg: lean, capacityKg: frameCapacityKg(lean));
}

/// Capacity of the standard frame for [sex], used by the reference score.
double referenceFrameCapacity(String sex) {
  final FrameEstimate frame = frameEstimate(
    sex: sex,
    weightKg: sex == 'female' ? kReferenceFemaleWeightKg : kReferenceMaleWeightKg,
    heightCm: sex == 'female' ? kReferenceFemaleHeightCm : kReferenceMaleHeightCm,
  );
  return frame.capacityKg;
}
