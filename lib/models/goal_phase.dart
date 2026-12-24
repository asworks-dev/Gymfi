// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'json_helpers.dart';

/// One stretch of the journey under a single goal: `lose`, `maintain`, `build`
/// or `recomp`. The app keeps every phase, so a user who cuts, bulks, cuts
/// again and then maintains over several years still has each stretch and the
/// weigh-ins that belong to it.
class GoalPhase {
  const GoalPhase({
    required this.id,
    required this.goal,
    required this.startDate,
    this.inferred = false,
  });

  static const Set<String> goals = <String>{
    'lose',
    'maintain',
    'build',
    'recomp',
  };

  final String id;

  /// `lose`, `maintain`, `build` or `recomp`.
  final String goal;

  /// `yyyy-MM-dd`, the first day this goal applied.
  final String startDate;

  /// True when the start is a guess, not a day the user picked. A goal saved
  /// before phases existed is dated by the first weigh-in.
  final bool inferred;

  GoalPhase copyWith({String? goal, String? startDate, bool? inferred}) {
    return GoalPhase(
      id: id,
      goal: goal ?? this.goal,
      startDate: startDate ?? this.startDate,
      inferred: inferred ?? this.inferred,
    );
  }

  factory GoalPhase.fromJson(Map<String, dynamic> json) {
    final String goal = jStr(json['goal'], 'maintain');
    return GoalPhase(
      id: jStr(json['id']),
      goal: goals.contains(goal) ? goal : 'maintain',
      startDate: jStr(json['startDate']),
      inferred: jBool(json['inferred']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'goal': goal,
    'startDate': startDate,
    'inferred': inferred,
  };
}
