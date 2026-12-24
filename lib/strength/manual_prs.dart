// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import '../models/manual_lift.dart';
import 'standards.dart';

/// Helpers for hand-logged PRs.
///
/// A PR can be any exercise. Only the ranked lifts carry a standard, so only
/// those move a rank; the rest stay as history for their muscle. Old
/// entries were saved with just a `liftId`, so every helper falls back to the
/// standard's own name and muscle.

/// The reference lift this PR scores against, or null.
LiftStandard? manualLiftStandard(ManualLift entry) =>
    entry.liftId.isEmpty ? null : liftStandardById(entry.liftId);

/// True when this PR counts toward its muscle's rank.
bool manualLiftRanks(ManualLift entry) => manualLiftStandard(entry) != null;

/// The name to show for the entry.
String manualLiftName(ManualLift entry) {
  if (entry.exerciseName.isNotEmpty) return entry.exerciseName;
  return manualLiftStandard(entry)?.name ?? 'PR';
}

/// The muscle the entry belongs to.
String manualLiftMuscleId(ManualLift entry) {
  if (entry.muscleId.isNotEmpty) return entry.muscleId;
  return manualLiftStandard(entry)?.muscleId ?? '';
}

/// Every hand-logged PR for one muscle, newest first.
List<ManualLift> manualLiftsForMuscle(
  List<ManualLift> entries,
  String muscleId,
) {
  final List<ManualLift> list = entries
      .where((ManualLift entry) => manualLiftMuscleId(entry) == muscleId)
      .toList(growable: false);
  return list..sort((ManualLift a, ManualLift b) => b.date.compareTo(a.date));
}
