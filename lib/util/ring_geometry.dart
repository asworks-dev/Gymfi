// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:math' as math;

/// One drawn arc of the seven-session ring.
class RingSegment {
  const RingSegment(this.start, this.sweep);

  final double start;
  final double sweep;
}

/// Splits a full circle into seven arcs whose round caps still leave
/// [gapPx] of empty space between them.
///
/// A round cap paints half a stroke past each arc end, so a segment must be
/// shortened by the whole stroke plus the wanted gap. Using a fixed angular
/// gap instead let the caps overlap once the stroke grew.
List<RingSegment> weekRingSegments({
  required double stroke,
  required double radius,
  double gapPx = 9,
}) {
  if (radius <= 0) return const <RingSegment>[];
  const double sweep = math.pi * 2 / 7;
  final double gapAngle = (stroke + gapPx) / radius;
  final double arc = sweep - gapAngle;
  if (arc <= 0) return const <RingSegment>[];
  return <RingSegment>[
    for (int i = 0; i < 7; i++)
      RingSegment(-math.pi / 2 + i * sweep + gapAngle / 2, arc),
  ];
}
