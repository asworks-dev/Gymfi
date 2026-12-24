// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'json_helpers.dart';
import 'workout.dart';

/// One logged set: the weight and reps the user did, and whether it counts.
class SetEntry {
  const SetEntry({this.weight = 0, this.reps = 0, this.done = false});

  final double weight;
  final int reps;
  final bool done;

  SetEntry copyWith({double? weight, int? reps, bool? done}) => SetEntry(
        weight: weight ?? this.weight,
        reps: reps ?? this.reps,
        done: done ?? this.done,
      );

  factory SetEntry.fromJson(Map<String, dynamic> json) => SetEntry(
        weight: jNum(json['w']),
        reps: jInt(json['r']),
        done: jBool(json['d']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'w': weight,
        'r': reps,
        'd': done,
      };
}

/// The session in progress: the sets entered for each exercise and the
/// exercises the user checked off. Persisted so a reload keeps the session.
class SessionDraft {
  const SessionDraft({
    required this.dateKey,
    required this.dayId,
    this.sets = const <String, List<SetEntry>>{},
    this.done = const <String>{},
    this.markAllTold = false,
  });

  final String dateKey;
  final String dayId;

  /// Exercise id → its sets, in the order the user entered them.
  final Map<String, List<SetEntry>> sets;

  /// Exercise ids the user marked complete.
  final Set<String> done;

  /// True once the mark-all warning was shown today, so the other checkpoints
  /// of the same day mark without asking again.
  final bool markAllTold;

  /// A draft pre-filled from the day's plan: planned sets, planned weight.
  factory SessionDraft.startFor(WorkoutDay day, String dateKey) {
    return SessionDraft(
      dateKey: dateKey,
      dayId: day.id,
      sets: <String, List<SetEntry>>{
        for (final Exercise exercise in day.exercises) exercise.id: planSets(exercise),
      },
    );
  }

  /// The rows an exercise starts with, used for the draft and for exercises
  /// added to the day while the session is open.
  static List<SetEntry> planSets(Exercise exercise) {
    final RegExpMatch? match = RegExp(r'\d+').firstMatch(exercise.reps);
    final int reps = match == null ? 10 : int.parse(match.group(0)!);
    return <SetEntry>[
      for (int i = 0; i < exercise.sets.clamp(1, 12); i++)
        SetEntry(weight: exercise.weight, reps: reps),
    ];
  }

  List<SetEntry> setsFor(String exerciseId) => sets[exerciseId] ?? const <SetEntry>[];

  bool isChecked(String exerciseId) => done.contains(exerciseId);

  int get checkedCount => done.length;

  bool get hasWork =>
      done.isNotEmpty || sets.values.any((List<SetEntry> list) => list.any((SetEntry s) => s.done));

  SessionDraft copyWith({
    Map<String, List<SetEntry>>? sets,
    Set<String>? done,
    bool? markAllTold,
  }) =>
      SessionDraft(
        dateKey: dateKey,
        dayId: dayId,
        sets: sets ?? this.sets,
        done: done ?? this.done,
        markAllTold: markAllTold ?? this.markAllTold,
      );

  factory SessionDraft.fromJson(Map<String, dynamic> json) {
    final Map<String, List<SetEntry>> sets = <String, List<SetEntry>>{};
    for (final MapEntry<String, dynamic> entry in jMap(json['sets']).entries) {
      final Object? rows = entry.value;
      if (rows is! List) continue;
      sets[entry.key] = rows.map((Object? row) => SetEntry.fromJson(jMap(row))).toList();
    }
    final Object? done = json['done'];
    return SessionDraft(
      dateKey: jStr(json['date']),
      dayId: jStr(json['dayId']),
      sets: sets,
      done: done is List ? done.whereType<String>().toSet() : <String>{},
      markAllTold: jBool(json['told']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'date': dateKey,
        'dayId': dayId,
        'sets': <String, dynamic>{
          for (final MapEntry<String, List<SetEntry>> entry in sets.entries)
            entry.key: entry.value.map((SetEntry s) => s.toJson()).toList(),
        },
        'done': done.toList(growable: false),
        if (markAllTold) 'told': true,
      };
}
