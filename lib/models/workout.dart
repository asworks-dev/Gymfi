// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import '../util/units.dart';
import 'json_helpers.dart';

/// One set that was actually performed. Stored on a logged exercise so a
/// session keeps 60/65/70 instead of one flattened number.
class PerformedSet {
  const PerformedSet({required this.weight, required this.reps});

  final double weight;
  final int reps;

  factory PerformedSet.fromJson(Map<String, dynamic> json) => PerformedSet(
        weight: jNum(json['w']),
        reps: jInt(json['r']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{'w': weight, 'r': reps};
}

class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.sets,
    required this.reps,
    required this.weight,
    required this.unit,
    this.catalogId = '',
    this.mode = 'reps',
    this.muscles = const <String>[],
    this.equipment = '',
    this.art = '',
    this.steps = const <String>[],
    this.demo = '',
    this.note = '',
    this.notePinned = true,
    this.performedSets = const <PerformedSet>[],
  });

  final String id;
  final String name;
  final int sets;
  final String reps;
  final double weight;

  /// `kg` or `lbs`.
  final String unit;

  /// Library id when it came from the picker; empty for a typed-in name.
  final String catalogId;

  /// `reps`, `time` or `distance` — what the set row asks for.
  final String mode;

  /// Muscle ids from the library entry, used by the day's body diagram.
  final List<String> muscles;
  final String equipment;

  /// Animation slug under `assets/art/`.
  final String art;

  /// How to perform it, copied from the library entry.
  final List<String> steps;

  /// A demo the user attached: an image path, a data URL, or a video link.
  final String demo;

  /// A tip for the next time this exercise comes up.
  final String note;

  /// True keeps the note on every visit; false shows it once, then removes it.
  final bool notePinned;

  /// The sets that were actually done. Empty on a plan exercise and on logs
  /// written before per-set logging existed.
  final List<PerformedSet> performedSets;

  Exercise copyWith({
    String? name,
    int? sets,
    String? reps,
    double? weight,
    String? unit,
    String? catalogId,
    String? mode,
    List<String>? muscles,
    String? equipment,
    String? art,
    List<String>? steps,
    String? demo,
    String? note,
    bool? notePinned,
    List<PerformedSet>? performedSets,
  }) {
    return Exercise(
      id: id,
      name: name ?? this.name,
      sets: sets ?? this.sets,
      reps: reps ?? this.reps,
      weight: weight ?? this.weight,
      unit: unit ?? this.unit,
      catalogId: catalogId ?? this.catalogId,
      mode: mode ?? this.mode,
      muscles: muscles ?? this.muscles,
      equipment: equipment ?? this.equipment,
      art: art ?? this.art,
      steps: steps ?? this.steps,
      demo: demo ?? this.demo,
      note: note ?? this.note,
      notePinned: notePinned ?? this.notePinned,
      performedSets: performedSets ?? this.performedSets,
    );
  }

  factory Exercise.fromJson(Map<String, dynamic> json) {
    final String unit = jStr(json['unit'], 'kg');
    final String mode = jStr(json['mode'], 'reps');
    return Exercise(
      id: jStr(json['id']),
      name: jStr(json['name']),
      sets: jInt(json['sets'], 3),
      reps: jStr(json['reps'], '10'),
      weight: jNum(json['weight']),
      unit: canonicalWeightUnit(unit),
      catalogId: jStr(json['catalogId']),
      mode: mode == 'time' || mode == 'distance' ? mode : 'reps',
      muscles: _stringList(json['muscles']),
      equipment: jStr(json['equipment']),
      art: jStr(json['art']),
      steps: _stringList(json['steps']),
      demo: jStr(json['demo']),
      note: jStr(json['note']),
      notePinned: json['notePinned'] == null ? true : jBool(json['notePinned']),
      performedSets:
          jMapList(json['performedSets']).map(PerformedSet.fromJson).toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'sets': sets,
        'reps': reps,
        'weight': weight,
        'unit': unit,
        if (catalogId.isNotEmpty) 'catalogId': catalogId,
        if (mode != 'reps') 'mode': mode,
        if (muscles.isNotEmpty) 'muscles': muscles,
        if (equipment.isNotEmpty) 'equipment': equipment,
        if (art.isNotEmpty) 'art': art,
        if (steps.isNotEmpty) 'steps': steps,
        if (demo.isNotEmpty) 'demo': demo,
        if (note.isNotEmpty) 'note': note,
        if (note.isNotEmpty) 'notePinned': notePinned,
        if (performedSets.isNotEmpty)
          'performedSets': performedSets
              .map((PerformedSet set) => set.toJson())
              .toList(growable: false),
      };
}

List<String> _stringList(Object? value) => value is List
    ? value.whereType<String>().where((String entry) => entry.isNotEmpty).toList(growable: false)
    : const <String>[];

class WorkoutDay {
  const WorkoutDay({
    required this.id,
    required this.title,
    required this.exercises,
    this.muscles = const <String>[],
    this.icon = '',
    this.note = '',
    this.notePinned = true,
  });

  final String id;
  final String title;
  final List<Exercise> exercises;

  /// Muscle ids the day targets. Empty means "read them from the exercises".
  final List<String> muscles;

  /// A [kDayGlyphs] key. Empty means "guess it from the title".
  final String icon;

  /// A comment for this day, shown on the day card.
  final String note;

  /// True keeps the note until it is edited; false shows it once, and the X
  /// removes it.
  final bool notePinned;

  WorkoutDay copyWith({
    String? title,
    List<Exercise>? exercises,
    List<String>? muscles,
    String? icon,
    String? note,
    bool? notePinned,
  }) {
    return WorkoutDay(
      id: id,
      title: title ?? this.title,
      exercises: exercises ?? this.exercises,
      muscles: muscles ?? this.muscles,
      icon: icon ?? this.icon,
      note: note ?? this.note,
      notePinned: notePinned ?? this.notePinned,
    );
  }

  factory WorkoutDay.fromJson(Map<String, dynamic> json) {
    return WorkoutDay(
      id: jStr(json['id']),
      title: jStr(json['title'], 'Day'),
      exercises: jMapList(json['exercises']).map(Exercise.fromJson).toList(growable: false),
      muscles: _stringList(json['muscles']),
      icon: jStr(json['icon']),
      note: jStr(json['note']),
      notePinned: json['notePinned'] == null ? true : jBool(json['notePinned']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'exercises': exercises.map((Exercise e) => e.toJson()).toList(growable: false),
        if (muscles.isNotEmpty) 'muscles': muscles,
        if (icon.isNotEmpty) 'icon': icon,
        if (note.isNotEmpty) 'note': note,
        if (note.isNotEmpty) 'notePinned': notePinned,
      };
}

class WorkoutSplit {
  const WorkoutSplit({required this.name, required this.days, this.isConfigured = false});

  final String name;
  final List<WorkoutDay> days;
  final bool isConfigured;

  static WorkoutSplit get initial => const WorkoutSplit(
        name: 'Default Split',
        days: <WorkoutDay>[
          WorkoutDay(id: '1', title: 'Push Day', exercises: <Exercise>[]),
          WorkoutDay(id: '2', title: 'Pull Day', exercises: <Exercise>[]),
          WorkoutDay(id: '3', title: 'Leg Day', exercises: <Exercise>[]),
        ],
      );

  WorkoutSplit copyWith({String? name, List<WorkoutDay>? days, bool? isConfigured}) {
    return WorkoutSplit(
      name: name ?? this.name,
      days: days ?? this.days,
      isConfigured: isConfigured ?? this.isConfigured,
    );
  }

  factory WorkoutSplit.fromJson(Map<String, dynamic> json) {
    final List<WorkoutDay> days = jMapList(json['days']).map(WorkoutDay.fromJson).toList();
    return WorkoutSplit(
      name: jStr(json['name'], 'Default Split'),
      days: days.isEmpty ? WorkoutSplit.initial.days : days,
      isConfigured: jBool(json['isConfigured']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'days': days.map((WorkoutDay d) => d.toJson()).toList(growable: false),
        'isConfigured': isConfigured,
      };
}

class WorkoutLog {
  const WorkoutLog({
    required this.id,
    required this.date,
    required this.dayId,
    required this.dayTitle,
    required this.exercises,
  });

  final String id;

  /// `yyyy-MM-dd`.
  final String date;
  final String dayId;
  final String dayTitle;
  final List<Exercise> exercises;

  factory WorkoutLog.fromJson(Map<String, dynamic> json) {
    return WorkoutLog(
      id: jStr(json['id']),
      date: jStr(json['date']),
      dayId: jStr(json['dayId']),
      dayTitle: jStr(json['dayTitle']),
      exercises: jMapList(json['exercises']).map(Exercise.fromJson).toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'date': date,
        'dayId': dayId,
        'dayTitle': dayTitle,
        'exercises': exercises.map((Exercise e) => e.toJson()).toList(growable: false),
      };
}
