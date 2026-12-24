// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import '../models/goal_phase.dart';
import '../models/user_settings.dart';
import '../models/weight_entry.dart';
import 'dates.dart';
import 'units.dart';

/// The id of the phase the app makes up for a profile saved before phases
/// existed. It is swapped for a real id the first time the goal changes.
const String implicitPhaseId = 'implicit';

/// One goal phase with the weigh-ins that fall inside it.
class GoalPhaseSpan {
  const GoalPhaseSpan({
    required this.phase,
    required this.index,
    required this.weights,
    required this.endDate,
  });

  final GoalPhase phase;

  /// Position in the full list, oldest first.
  final int index;

  /// Weigh-ins inside the window, oldest first.
  final List<WeightEntry> weights;

  /// `yyyy-MM-dd` of the first day of the next phase, or null while this is
  /// the phase running now. The next start is exclusive, so a weigh-in on the
  /// day the goal changed counts for the new phase.
  final String? endDate;

  bool get isCurrent => endDate == null;
}

/// The phases that apply to [settings]. A profile with no saved list — one
/// from before phases, or a restored old backup — becomes a single phase dated
/// by the first weigh-in (today when there is none) and marked inferred so the
/// UI never presents the guess as a real start. Nothing is written until the
/// user changes the goal.
List<GoalPhase> effectiveGoalPhases(
  UserSettings settings,
  List<WeightEntry> weights, {
  DateTime? now,
}) {
  final List<GoalPhase> saved = settings.goalPhases;
  if (saved.isNotEmpty) {
    final List<GoalPhase> sorted = saved.toList()
      ..sort((GoalPhase a, GoalPhase b) => a.startDate.compareTo(b.startDate));
    return sorted;
  }
  final DateTime at = now ?? DateTime.now();
  return <GoalPhase>[
    GoalPhase(
      id: implicitPhaseId,
      goal: settings.goal,
      startDate: weights.isEmpty ? dateKeyOf(at) : weights.first.date,
      inferred: true,
    ),
  ];
}

/// Every phase with its own weigh-ins, oldest phase first.
List<GoalPhaseSpan> goalPhaseSpans(
  List<WeightEntry> weights,
  List<GoalPhase> phases,
) {
  return <GoalPhaseSpan>[
    for (int i = 0; i < phases.length; i++)
      GoalPhaseSpan(
        phase: phases[i],
        index: i,
        endDate: i + 1 < phases.length ? phases[i + 1].startDate : null,
        weights: <WeightEntry>[
          for (final WeightEntry entry in weights)
            if ((i == 0 || entry.date.compareTo(phases[i].startDate) >= 0) &&
                (i + 1 >= phases.length ||
                    entry.date.compareTo(phases[i + 1].startDate) < 0))
              entry,
        ],
      ),
  ];
}

/// A marker at the first weigh-in of a phase after the first. The chart draws
/// a dashed break there so a cut line and a bulk line are not read as one.
class PhaseBreak {
  const PhaseBreak({required this.weightIndex, required this.label});

  /// Index into the full weights list, oldest first.
  final int weightIndex;

  /// Short goal name for the marker, e.g. `BULK`.
  final String label;
}

/// One break per later phase that has a weigh-in. A phase with no weigh-ins
/// has nothing to mark, because no point on the line belongs to it.
List<PhaseBreak> phaseBreaks(
  List<WeightEntry> weights,
  List<GoalPhaseSpan> spans,
) {
  final List<PhaseBreak> breaks = <PhaseBreak>[];
  for (final GoalPhaseSpan span in spans.skip(1)) {
    if (span.weights.isEmpty) continue;
    final WeightEntry first = span.weights.first;
    int at = -1;
    for (int i = 0; i < weights.length; i++) {
      if (weights[i].id == first.id && weights[i].date == first.date) {
        at = i;
        break;
      }
    }
    if (at <= 0) continue;
    breaks.add(
      PhaseBreak(
        weightIndex: at,
        label: goalShortLabel(span.phase.goal).toUpperCase(),
      ),
    );
  }
  return breaks;
}

/// `CUT · OCT 1 – NOV 2, 2026` — the goal and the dates its weigh-ins cover.
/// A phase with no weigh-ins shows the goal alone, because there is no range.
String phaseRangeTitle(GoalPhaseSpan span) {
  final String label = goalShortLabel(span.phase.goal).toUpperCase();
  if (span.weights.isEmpty) return label;
  final DateTime first = parseDateKey(span.weights.first.date);
  final DateTime last = parseDateKey(span.weights.last.date);
  if (isSameDay(first, last)) return '$label · ${shortDate(first).toUpperCase()}';
  return '$label · ${dateRangeLabel(first, last).toUpperCase()}';
}

/// `CUT · OCT 1` — the chip that picks this phase on the share sheet.
String phaseChipLabel(GoalPhaseSpan span) =>
    '${goalShortLabel(span.phase.goal).toUpperCase()} · '
    '${shortDate(parseDateKey(span.phase.startDate)).toUpperCase()}';
