// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import '../models/workout.dart';
import 'dates.dart';
import 'muscles.dart';
import 'units.dart';

/// Pure training maths shared by the Today page and the Progress page. Keeping
/// them out of the widgets makes every number testable without a pump.

/// Working time per set, used for the "Time" readout. The app does not run a
/// session timer, so time is derived from logged sets and labelled as an
/// estimate wherever it is shown.
const int kMinutesPerSet = 3;

DateTime startOfDay(DateTime date) => DateTime(date.year, date.month, date.day);

/// Weeks start on Monday, matching the week strip.
DateTime startOfWeek(DateTime date) {
  final DateTime day = startOfDay(date);
  return day.subtract(Duration(days: day.weekday - 1));
}

/// Parses the leading number out of `8`, `8-12` or `AMRAP 8`; 0 when there is
/// no number to read.
int repsOf(Exercise exercise) {
  final RegExpMatch? match = RegExp(r'\d+').firstMatch(exercise.reps);
  return match == null ? 0 : int.parse(match.group(0)!);
}

/// Every performed set. A log written before per-set data existed falls back
/// to one synthetic set, so PRs and estimates still work.
List<PerformedSet> performedSetsOf(Exercise exercise) {
  if (exercise.performedSets.isNotEmpty) return exercise.performedSets;
  final int reps = repsOf(exercise);
  if (reps <= 0) return const <PerformedSet>[];
  return <PerformedSet>[PerformedSet(weight: exercise.weight, reps: reps)];
}

/// Set count for a plan or a log.
int setsOf(Exercise exercise) =>
    exercise.performedSets.isNotEmpty ? exercise.performedSets.length : exercise.sets;

/// Weight × reps, summed over the sets that were actually done. Mixed lb/kg
/// history still adds up because every set is converted to kilograms.
double volumeKgOf(Exercise exercise) {
  // Seconds and kilometres are not reps; only a rep-mode exercise has a
  // meaningful weight × reps volume.
  if (exercise.mode != 'reps') return 0;
  if (exercise.performedSets.isNotEmpty) {
    double total = 0;
    for (final PerformedSet set in exercise.performedSets) {
      total += toKg(set.weight, exercise.unit) * set.reps;
    }
    return total;
  }
  return toKg(exercise.weight, exercise.unit) * exercise.sets * repsOf(exercise);
}

bool isInRange(WorkoutLog log, DateTime from, DateTime to) {
  final DateTime date = parseDateKey(log.date);
  return !date.isBefore(startOfDay(from)) && !date.isAfter(startOfDay(to));
}

List<WorkoutLog> logsBetween(
  List<WorkoutLog> logs,
  DateTime from,
  DateTime to,
) =>
    logs
        .where((WorkoutLog log) => isInRange(log, from, to))
        .toList(growable: false);

double volumeKgBetween(List<WorkoutLog> logs, DateTime from, DateTime to) {
  double total = 0;
  for (final WorkoutLog log in logsBetween(logs, from, to)) {
    for (final Exercise exercise in log.exercises) {
      total += volumeKgOf(exercise);
    }
  }
  return total;
}

int setsBetween(List<WorkoutLog> logs, DateTime from, DateTime to) {
  int total = 0;
  for (final WorkoutLog log in logsBetween(logs, from, to)) {
    for (final Exercise exercise in log.exercises) {
      total += setsOf(exercise);
    }
  }
  return total;
}

/// Sessions whose best weight beats every earlier session of the same exercise.
/// A first-ever lift is not counted: with no earlier record there is nothing to
/// beat, so a beginner would otherwise see every exercise as a PR.
int prsBetween(List<WorkoutLog> logs, DateTime from, DateTime to) {
  final Map<String, double> bestInRange = <String, double>{};
  final Map<String, double> bestBefore = <String, double>{};
  final DateTime start = startOfDay(from);
  final DateTime end = startOfDay(to);
  for (final WorkoutLog log in logs) {
    final DateTime date = parseDateKey(log.date);
    final bool inRange = !date.isBefore(start) && !date.isAfter(end);
    if (date.isAfter(end)) continue;
    for (final Exercise exercise in log.exercises) {
      final String key = exercise.name.trim().toLowerCase();
      if (key.isEmpty) continue;
      for (final PerformedSet set in performedSetsOf(exercise)) {
        final double kg = toKg(set.weight, exercise.unit);
        if (kg <= 0) continue;
        final Map<String, double> target = inRange ? bestInRange : bestBefore;
        if ((target[key] ?? 0) < kg) target[key] = kg;
      }
    }
  }
  int count = 0;
  for (final MapEntry<String, double> entry in bestInRange.entries) {
    final double? previous = bestBefore[entry.key];
    if (previous != null && entry.value > previous + 0.001) count++;
  }
  return count;
}

/// Days that count as training: a logged session, or a "trained, did not log"
/// mark. The streak tolerates today still being empty.
int streakDays(
  List<WorkoutLog> logs,
  Map<String, String> dayMarks,
  DateTime today,
) {
  final Set<String> active = <String>{
    for (final WorkoutLog log in logs) log.date,
    for (final MapEntry<String, String> entry in dayMarks.entries)
      if (entry.value == 'trained') entry.key,
  };
  DateTime cursor = startOfDay(today);
  if (!active.contains(dateKeyOf(cursor))) {
    cursor = cursor.subtract(const Duration(days: 1));
  }
  int streak = 0;
  while (active.contains(dateKeyOf(cursor))) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 1));
  }
  return streak;
}

/// Sets logged per `yyyy-MM-dd`, used for the activity grid.
Map<String, int> setsByDate(List<WorkoutLog> logs) {
  final Map<String, int> out = <String, int>{};
  for (final WorkoutLog log in logs) {
    int sets = 0;
    for (final Exercise exercise in log.exercises) {
      sets += setsOf(exercise);
    }
    out[log.date] = (out[log.date] ?? 0) + sets;
  }
  return out;
}

/// Activity grid intensity, 0 (nothing) to 4 (a long session).
int activityLevel(int sets) {
  if (sets <= 0) return 0;
  if (sets <= 6) return 1;
  if (sets <= 12) return 2;
  if (sets <= 18) return 3;
  return 4;
}

/// Primary muscle receives every set, secondaries half of them.
Map<String, double> muscleSetsBetween(
  List<WorkoutLog> logs,
  DateTime from,
  DateTime to,
) {
  final Map<String, double> out = <String, double>{};
  for (final WorkoutLog log in logsBetween(logs, from, to)) {
    for (final Exercise exercise in log.exercises) {
      final List<String> muscles = musclesForExercise(exercise.name);
      final int exerciseSets = setsOf(exercise);
      if (muscles.isEmpty || exerciseSets <= 0) continue;
      out[muscles.first] = (out[muscles.first] ?? 0) + exerciseSets;
      for (final String secondary in muscles.skip(1)) {
        out[secondary] = (out[secondary] ?? 0) + exerciseSets / 2;
      }
    }
  }
  return out;
}

/// 0..1 fill for one muscle, scaled so [days] of training at its weekly target
/// counts as full.
double muscleHeat(String muscleId, double sets, int days) {
  final Muscle? muscle = muscleById(muscleId);
  if (muscle == null) return 0;
  final double target = muscle.weeklyTarget * (days / 7);
  if (target <= 0) return sets > 0 ? 1 : 0;
  return (sets / target).clamp(0.0, 1.0);
}

/// Total working sets in one session.
int sessionSets(WorkoutLog log) =>
    log.exercises.fold<int>(0, (int sum, Exercise e) => sum + setsOf(e));

/// Volume of one session, in kilograms so mixed units still add up.
double sessionVolumeKg(WorkoutLog log) =>
    log.exercises.fold<double>(0, (double sum, Exercise e) => sum + volumeKgOf(e));

/// Sessions for one calendar month, newest first.
List<WorkoutLog> logsInMonth(List<WorkoutLog> logs, DateTime month) {
  final List<WorkoutLog> out = logs.where((WorkoutLog log) {
    final DateTime date = parseDateKey(log.date);
    return date.year == month.year && date.month == month.month;
  }).toList();
  out.sort((WorkoutLog a, WorkoutLog b) => b.date.compareTo(a.date));
  return out;
}

/// Working sets one pass through the split plans for each muscle. Primary mover
/// takes the sets, secondaries half, matching [muscleSetsBetween].
Map<String, double> plannedMuscleSets(WorkoutSplit split) {
  final Map<String, double> out = <String, double>{};
  for (final WorkoutDay day in split.days) {
    for (final Exercise exercise in day.exercises) {
      final List<String> muscles = musclesForExercise(exercise.name);
      if (muscles.isEmpty || exercise.sets <= 0) continue;
      out[muscles.first] = (out[muscles.first] ?? 0) + exercise.sets;
      for (final String secondary in muscles.skip(1)) {
        out[secondary] = (out[secondary] ?? 0) + exercise.sets / 2;
      }
    }
  }
  return out;
}

/// Target sets per muscle for a [days]-long window. The user's own split wins
/// when it plans that muscle; the default weekly target covers muscles the
/// split never names, so every row still has a denominator.
Map<String, double> muscleTargets(WorkoutSplit split, int days) {
  final Map<String, double> plan = plannedMuscleSets(split);
  return <String, double>{
    for (final Muscle muscle in kMuscles)
      muscle.id: ((plan[muscle.id] ?? 0) > 0
              ? plan[muscle.id]!
              : muscle.weeklyTarget) *
          days / 7,
  };
}

/// `45 min`, `6h`, `6h 20m` — used by history and the reports.
String minutesLabel(int minutes) {
  if (minutes < 60) return '$minutes min';
  final int hours = minutes ~/ 60;
  final int rest = minutes % 60;
  return rest == 0 ? '${hours}h' : '${hours}h ${rest}m';
}

/// `12.4k`, `980`, `1.2M` — keeps the stat cells readable at phone widths.
String compactNumber(double value) {
  if (value.abs() >= 1000000) {
    return '${(value / 1000000).toStringAsFixed(1)}M';
  }
  if (value.abs() >= 1000) {
    return '${(value / 1000).toStringAsFixed(1)}k';
  }
  return value.round().toString();
}
