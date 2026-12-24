// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import '../models/goal_phase.dart';
import '../models/weight_entry.dart';
import 'dates.dart';
import 'goal_phases.dart';
import 'units.dart';

/// The big number under the goal: the real change from the first weigh-in to
/// the latest, signed, in the unit the user reads.
String progressChangeLabel(List<WeightEntry> weights, String unit) {
  if (weights.isEmpty) return '—';
  final double delta = fromKg(
    toKg(weights.last.weight, weights.last.unit) -
        toKg(weights.first.weight, weights.first.unit),
    unit,
  );
  final double rounded = double.parse(delta.abs().toStringAsFixed(1));
  final String sign = delta > 0.049 ? '+' : (delta < -0.049 ? '−' : '');
  return '$sign${trimNumber(rounded)} $unit';
}

/// `LOST SINCE SEP 14`, `GAINED SINCE …`, `HELD SINCE …`, or
/// `SINCE YOU STARTED` before the first weigh-in. The word follows the trend
/// itself, not the goal: a bulk that lost two kilos reads `LOST`, so the words
/// and the number can never disagree.
String progressSinceLabel(List<WeightEntry> weights) {
  if (weights.isEmpty) return 'SINCE YOU STARTED';
  final String start = shortDate(parseDateKey(weights.first.date)).toUpperCase();
  if (weights.length == 1) return 'STARTED $start';
  final double delta = toKg(weights.last.weight, weights.last.unit) -
      toKg(weights.first.weight, weights.first.unit);
  if (delta > 0.049) return 'GAINED SINCE $start';
  if (delta < -0.049) return 'LOST SINCE $start';
  return 'HELD SINCE $start';
}

/// `PHASE STARTED DEC 12` — the label shown when the current phase has no
/// weigh-in yet, so there is no first weight to count from.
String phaseSinceLabel(GoalPhase phase) =>
    'PHASE STARTED ${shortDate(parseDateKey(phase.startDate)).toUpperCase()}';

/// `PHASE 2 OF 3 · STARTED OCT 1`, or `… · SINCE OCT 1 (EST.)` for a phase
/// whose start the app had to guess.
String phaseMetaLabel(GoalPhaseSpan span, int total) {
  final String start =
      shortDate(parseDateKey(span.phase.startDate)).toUpperCase();
  final String position = 'PHASE ${span.index + 1} OF $total';
  return span.phase.inferred
      ? '$position · SINCE $start (EST.)'
      : '$position · STARTED $start';
}
