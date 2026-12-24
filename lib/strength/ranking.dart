// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import '../models/manual_lift.dart';
import '../models/workout.dart';
import '../util/muscles.dart';
import '../util/training_stats.dart';
import '../util/units.dart';
import 'agefactor.dart';
import 'frame.dart';
import 'profile_adapter.dart';
import 'standards.dart';
import 'strength.dart';

/// A tier plus the sub-level and progress the UI needs.
class TierPlacement {
  const TierPlacement({
    required this.tier,
    required this.tierIndex,
    required this.subLevel,
    required this.index,
    required this.progress,
    required this.nextTier,
  });

  final StrengthTier tier;
  final int tierIndex;

  /// 1 = III (bottom third), 2 = II, 3 = I (top third).
  final int subLevel;

  /// The raw, unrounded strength index.
  final double index;

  /// 0..1 through this tier. 1 at the top tier.
  final double progress;

  final StrengthTier? nextTier;

  String get subLevelLabel => switch (subLevel) {
        1 => 'III',
        2 => 'II',
        _ => 'I',
      };

  String get label => '${tier.label} $subLevelLabel';

  bool get hasNextTier => nextTier != null;

  /// Index of the next sub-level, or the next tier when this tier is full.
  /// Null only at Olympian I.
  double? get nextStepIndex {
    if (nextTier == null) {
      if (subLevel >= 3) return null;
      return tier.startIndex + kTopTierBand * subLevel / 3;
    }
    final double band = nextTier!.startIndex - tier.startIndex;
    if (subLevel < 3) return tier.startIndex + band * subLevel / 3;
    return nextTier!.startIndex;
  }

  String? get nextStepLabel {
    if (nextTier == null) {
      if (subLevel >= 3) return null;
      return '${tier.label} ${subLevel == 1 ? 'II' : 'I'}';
    }
    if (subLevel < 3) {
      return '${tier.label} ${subLevel == 1 ? 'II' : 'I'}';
    }
    return nextTier!.label;
  }
}

/// Index to tier, sub-level and progress. Index 0 is always valid.
TierPlacement placementFor(double index) {
  final double safe = index.isFinite && index > 0 ? index : 0;
  int found = 0;
  for (int i = kStrengthTiers.length - 1; i >= 0; i--) {
    if (safe >= kStrengthTiers[i].startIndex) {
      found = i;
      break;
    }
  }
  final StrengthTier tier = kStrengthTiers[found];
  final StrengthTier? next =
      found + 1 < kStrengthTiers.length ? kStrengthTiers[found + 1] : null;
  final double position = safe - tier.startIndex;
  if (next == null) {
    final int topLevel =
        (1 + (position / (kTopTierBand / 3)).floor()).clamp(1, 3);
    return TierPlacement(
      tier: tier,
      tierIndex: found,
      subLevel: topLevel,
      index: safe,
      progress: 1,
      nextTier: null,
    );
  }
  final double span = next.startIndex - tier.startIndex;
  final double progress = span <= 0 ? 0 : (position / span).clamp(0.0, 1.0);
  final int subLevel =
      span <= 0 ? 1 : (1 + (position / (span / 3)).floor()).clamp(1, 3);
  return TierPlacement(
    tier: tier,
    tierIndex: found,
    subLevel: subLevel,
    index: safe,
    progress: progress,
    nextTier: next,
  );
}

/// One lift's best result across training history and manual entries.
class LiftStrength {
  const LiftStrength({
    required this.standard,
    required this.bestIndex,
    required this.bestOneRepMaxKg,
    required this.bestWeightKg,
    required this.bestReps,
    required this.usualReps,
    required this.sessions,
    required this.bestDate,
    required this.manualCount,
  });

  final LiftStandard standard;
  final double bestIndex;
  final double bestOneRepMaxKg;
  final double bestWeightKg;
  final int bestReps;

  /// Most common reps across every entry for this lift; fallback 5.
  final int usualReps;

  /// Training sessions that contained this lift.
  final int sessions;

  /// `yyyy-MM-dd` of the best entry.
  final String bestDate;

  /// Hand-logged entries that count toward this lift.
  final int manualCount;

  bool get hasData => bestIndex > 0;
}

/// One body-map muscle, ranked from its lift.
class MuscleStrength {
  const MuscleStrength({
    required this.muscleId,
    required this.label,
    required this.index,
    required this.placement,
    required this.lift,
    required this.nextWeightKg,
    this.fromCarry = false,
  });

  final String muscleId;
  final String label;
  final double index;
  final TierPlacement placement;
  final LiftStrength lift;

  /// Weight for the next sub-level at the user's usual reps. 0 at Olympian I.
  final double nextWeightKg;

  /// True when the index comes from other lifts rather than this muscle's own
  /// lift. Only the forearms borrow strength this way: biceps, triceps and the
  /// pulling lifts carry a share of their index into the forearm rank.
  final bool fromCarry;

  String get nextRankLabel => placement.nextStepLabel ?? 'Top tier';

  bool get hasData => lift.hasData;
}

/// The whole page's numbers. Built from Settings, training history and manual
/// entries; the UI only reads this object.
class StrengthReport {
  const StrengthReport({
    required this.profile,
    required this.frame,
    required this.ageFactor,
    required this.overallIndex,
    required this.overall,
    required this.muscles,
    required this.lifts,
  });

  final StrengthProfile profile;
  final FrameEstimate frame;
  final double ageFactor;
  final double overallIndex;
  final TierPlacement overall;
  final List<MuscleStrength> muscles;
  final List<LiftStrength> lifts;

  bool get hasValidProfile => profile.isValid;

  MuscleStrength muscleById(String id) => muscles.firstWhere(
        (MuscleStrength muscle) => muscle.muscleId == id,
        orElse: () => muscles.first,
      );
}

/// Normalises punctuation, case and spacing so `Bent-Over Row` matches
/// `bent over row`.
String normaliseLiftName(String name) =>
    name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

/// The forearm index that other lifts earn without any direct wrist work.
///
/// Every lift in [kForearmCarry] adds [share] × its own index; the strongest
/// carried value wins, so one heavy pull is enough. A direct wrist curl above
/// that value always keeps its own rank.
double forearmCarryIndex(List<LiftStrength> lifts) {
  double best = 0;
  for (final LiftStrength lift in lifts) {
    final double? share = kForearmCarry[lift.standard.muscleId];
    if (share == null || lift.bestIndex <= 0) continue;
    final double carried = lift.bestIndex * share;
    if (carried > best) best = carried;
  }
  return best;
}

LiftStandard? liftForExerciseName(String name) {
  final String normalised = normaliseLiftName(name);
  if (normalised.isEmpty) return null;
  for (final LiftStandard standard in kLiftStandards) {
    for (final String alias in standard.aliases) {
      if (normaliseLiftName(alias) == normalised) return standard;
    }
  }
  return null;
}

/// Aggregates every source into one report.
///
/// * A lift's best is its highest index, not its heaviest weight, so reps
///   count too.
/// * A muscle takes its lift's index; a muscle with no lift is 0.
/// * The overall index is the mean of every muscle index.
/// * An invalid profile produces zeros instead of dividing by zero.
StrengthReport buildStrengthReport({
  required StrengthProfile profile,
  required List<WorkoutLog> logs,
  required List<ManualLift> manualLifts,
}) {
  final FrameEstimate frame = profile.isValid
      ? frameEstimate(
          sex: profile.sex,
          weightKg: profile.weightKg,
          heightCm: profile.heightCm,
        )
      : const FrameEstimate(leanMassKg: 0, capacityKg: 0);
  final double age = profile.isValid ? strengthAgeFactor(profile.age) : 0;

  final Map<String, _BestLift> best = <String, _BestLift>{};

  for (final WorkoutLog log in logs) {
    final Set<String> liftsInLog = <String>{};
    for (final Exercise exercise in log.exercises) {
      final LiftStandard? standard = liftForExerciseName(exercise.name);
      if (standard == null) continue;
      final List<PerformedSet> performed = performedSetsOf(exercise);
      if (performed.isEmpty) continue;
      final _BestLift? current = best[standard.id];
      _BestLift? attempt;
      for (final PerformedSet set in performed) {
        final double weightKg = toKg(set.weight, exercise.unit);
        if (weightKg <= 0 || set.reps <= 0) continue;
        final double oneRepMax = estimateOneRepMaxKg(
          weightKg: weightKg,
          reps: set.reps,
        );
        final _BestLift row = _BestLift(
          oneRepMaxKg: oneRepMax,
          weightKg: weightKg,
          reps: set.reps,
          index: strengthIndex(
            oneRepMaxKg: oneRepMax,
            lift: standard,
            sex: profile.sex,
            capacityKg: frame.capacityKg,
            ageFactor: age,
          ),
          date: log.date,
          manual: false,
          sessions: 0,
          manualCount: 0,
          repsCounts: <int, int>{set.reps: 1},
        );
        attempt = attempt == null ? row : attempt.merge(row);
      }
      if (attempt == null) continue;
      final bool firstForLift = liftsInLog.add(standard.id);
      final _BestLift candidate = attempt.withSessions(firstForLift ? 1 : 0);
      best[standard.id] = current == null ? candidate : current.merge(candidate);
    }
  }

  for (final ManualLift entry in manualLifts) {
    final LiftStandard? standard = liftStandardById(entry.liftId);
    if (standard == null) continue;
    final double oneRepMax = estimateOneRepMaxKg(
      weightKg: entry.weightKg,
      reps: entry.reps,
    );
    if (oneRepMax <= 0) continue;
    final double index = strengthIndex(
      oneRepMaxKg: oneRepMax,
      lift: standard,
      sex: profile.sex,
      capacityKg: frame.capacityKg,
      ageFactor: age,
    );
    final _BestLift candidate = _BestLift(
      oneRepMaxKg: oneRepMax,
      weightKg: entry.weightKg,
      reps: entry.reps,
      index: index,
      date: entry.date,
      manual: true,
      sessions: 0,
      manualCount: 1,
      repsCounts: <int, int>{entry.reps: 1},
    );
    final _BestLift? current = best[standard.id];
    best[standard.id] = current == null ? candidate : current.merge(candidate);
  }

  final List<LiftStrength> lifts = <LiftStrength>[
    for (final LiftStandard standard in kLiftStandards)
      _liftStrength(standard, best[standard.id]),
  ];

  final List<MuscleStrength> muscles = <MuscleStrength>[
    for (final String muscleId in kRankedMuscleIds)
      _muscleStrength(muscleId, lifts, frame, age, profile),
  ];

  double sum = 0;
  for (final MuscleStrength muscle in muscles) {
    sum += muscle.index;
  }
  final double overall = muscles.isEmpty ? 0 : sum / muscles.length;

  return StrengthReport(
    profile: profile,
    frame: frame,
    ageFactor: age,
    overallIndex: overall,
    overall: placementFor(overall),
    muscles: List<MuscleStrength>.unmodifiable(muscles),
    lifts: List<LiftStrength>.unmodifiable(lifts),
  );
}

LiftStrength _liftStrength(LiftStandard standard, _BestLift? best) {
  return LiftStrength(
    standard: standard,
    bestIndex: best?.index ?? 0,
    bestOneRepMaxKg: best?.oneRepMaxKg ?? 0,
    bestWeightKg: best?.weightKg ?? 0,
    bestReps: best?.reps ?? 0,
    usualReps: best?.usualReps ?? 5,
    sessions: best?.sessions ?? 0,
    bestDate: best?.date ?? '',
    manualCount: best?.manualCount ?? 0,
  );
}

MuscleStrength _muscleStrength(
  String muscleId,
  List<LiftStrength> lifts,
  FrameEstimate frame,
  double age,
  StrengthProfile profile,
) {
  // A muscle can have more than one ranked lift. Every one of them counts;
  // the strongest eligible lift sets the muscle rank. The previous code took
  // the first standard and ignored the rest, which is why a second shoulder
  // lift never moved the rank.
  final List<LiftStandard> standards = kLiftStandards
      .where((LiftStandard lift) => lift.muscleId == muscleId)
      .toList(growable: false);
  LiftStrength? bestLift;
  for (final LiftStandard standard in standards) {
    final LiftStrength candidate = lifts.firstWhere(
      (LiftStrength entry) => entry.standard.id == standard.id,
    );
    if (bestLift == null || candidate.bestIndex > bestLift.bestIndex) {
      bestLift = candidate;
    }
  }
  final LiftStrength lift = bestLift!;
  final LiftStandard standard = lift.standard;
  double index = lift.bestIndex;
  bool fromCarry = false;
  if (muscleId == 'forearm') {
    final double carried = forearmCarryIndex(lifts);
    if (carried > index) {
      index = carried;
      fromCarry = true;
    }
  }
  final TierPlacement placement = placementFor(index);
  final int reps = lift.usualReps;
  final double? target = placement.nextStepIndex;
  final double nextWeight = target == null
      ? 0
      : weightForIndex(
          targetIndex: target,
          lift: standard,
          sex: profile.sex,
          capacityKg: frame.capacityKg,
          ageFactor: age,
          reps: reps,
        );
  return MuscleStrength(
    muscleId: muscleId,
    label: muscleById(muscleId)?.label ?? standard.name,
    index: index,
    placement: placement,
    lift: lift,
    nextWeightKg: nextWeight,
    fromCarry: fromCarry,
  );
}

class _BestLift {
  const _BestLift({
    required this.oneRepMaxKg,
    required this.weightKg,
    required this.reps,
    required this.index,
    required this.date,
    required this.manual,
    required this.sessions,
    required this.manualCount,
    required this.repsCounts,
  });

  final double oneRepMaxKg;
  final double weightKg;
  final int reps;
  final double index;
  final String date;
  final bool manual;
  final int sessions;
  final int manualCount;
  final Map<int, int> repsCounts;

  int get usualReps {
    if (repsCounts.isEmpty) return 5;
    int chosen = 5;
    int bestCount = -1;
    for (final MapEntry<int, int> entry in repsCounts.entries) {
      final int reps = entry.key.clamp(1, kRepsCap);
      final bool moreOften = entry.value > bestCount;
      final bool sameAndNearer =
          entry.value == bestCount && (reps - 5).abs() < (chosen - 5).abs();
      if (moreOften || sameAndNearer) {
        chosen = reps;
        bestCount = entry.value;
      }
    }
    return chosen;
  }

  _BestLift withSessions(int value) => _BestLift(
        oneRepMaxKg: oneRepMaxKg,
        weightKg: weightKg,
        reps: reps,
        index: index,
        date: date,
        manual: manual,
        sessions: value,
        manualCount: manualCount,
        repsCounts: repsCounts,
      );

  _BestLift merge(_BestLift other) {
    final bool better = other.index > index + 0.0001;
    return _BestLift(
      oneRepMaxKg: better ? other.oneRepMaxKg : oneRepMaxKg,
      weightKg: better ? other.weightKg : weightKg,
      reps: better ? other.reps : reps,
      index: better ? other.index : index,
      date: better ? other.date : date,
      manual: better ? other.manual : manual,
      sessions: sessions + other.sessions,
      manualCount: manualCount + other.manualCount,
      repsCounts: <int, int>{
        ...repsCounts,
        for (final MapEntry<int, int> entry in other.repsCounts.entries)
          entry.key: (repsCounts[entry.key] ?? 0) + entry.value,
      },
    );
  }
}
