// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'json_helpers.dart';

/// One entry of the bundled exercise library, or an exercise the user created.
class CatalogExercise {
  const CatalogExercise({
    required this.id,
    required this.name,
    required this.primary,
    this.secondary = const <String>[],
    this.equipment = 'Bodyweight',
    this.difficulty = 'Beginner',
    this.art = '',
    this.mode = 'reps',
    this.steps = const <String>[],
    this.demo = '',
    this.custom = false,
  });

  final String id;
  final String name;
  final String primary;
  final List<String> secondary;
  final String equipment;
  final String difficulty;

  /// Animation slug under `assets/art/`. Empty when the library has none.
  final String art;

  /// `reps`, `time` or `distance` — what the set row asks for.
  final String mode;
  final List<String> steps;

  /// An image path, data URL or video link the user attached, if any.
  final String demo;

  /// True for exercises the user made. They live in settings, not the asset.
  final bool custom;

  List<String> get muscles => <String>[primary, ...secondary];

  CatalogExercise copyWith({
    String? name,
    String? primary,
    List<String>? secondary,
    String? equipment,
    String? difficulty,
    String? art,
    String? mode,
    List<String>? steps,
    String? demo,
    bool? custom,
  }) =>
      CatalogExercise(
        id: id,
        name: name ?? this.name,
        primary: primary ?? this.primary,
        secondary: secondary ?? this.secondary,
        equipment: equipment ?? this.equipment,
        difficulty: difficulty ?? this.difficulty,
        art: art ?? this.art,
        mode: mode ?? this.mode,
        steps: steps ?? this.steps,
        demo: demo ?? this.demo,
        custom: custom ?? this.custom,
      );

  factory CatalogExercise.fromJson(Map<String, dynamic> json) {
    final String mode = jStr(json['mode'], 'reps');
    return CatalogExercise(
      id: jStr(json['id']),
      name: jStr(json['name']),
      primary: jStr(json['primary'], 'chest'),
      secondary: _strings(json['secondary']),
      equipment: jStr(json['equipment'], 'Bodyweight'),
      difficulty: jStr(json['difficulty'], 'Beginner'),
      art: jStr(json['art']),
      mode: mode == 'time' || mode == 'distance' ? mode : 'reps',
      steps: _strings(json['steps']),
      demo: jStr(json['demo']),
      custom: jBool(json['custom']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'primary': primary,
        'secondary': secondary,
        'equipment': equipment,
        'difficulty': difficulty,
        'art': art,
        'mode': mode,
        'steps': steps,
        if (demo.isNotEmpty) 'demo': demo,
        if (custom) 'custom': true,
      };

  static List<String> _strings(Object? value) => value is List
      ? value.whereType<String>().where((String e) => e.isNotEmpty).toList(growable: false)
      : const <String>[];
}

/// The six filter groups the picker shows, in the order it shows them.
const List<String> kMuscleGroups = <String>[
  'Chest',
  'Back',
  'Shoulders',
  'Arms',
  'Core',
  'Legs',
];

String muscleGroupOf(String muscleId) => switch (muscleId) {
      'chest' => 'Chest',
      'back' || 'lowerback' || 'trapezius' => 'Back',
      'shoulders' => 'Shoulders',
      'biceps' || 'triceps' || 'forearm' => 'Arms',
      'abdomen' || 'obliques' => 'Core',
      _ => 'Legs',
    };

String muscleLabelOf(String muscleId) => switch (muscleId) {
      'chest' => 'Chest',
      'back' => 'Back',
      'shoulders' => 'Shoulders',
      'biceps' => 'Biceps',
      'triceps' => 'Triceps',
      'forearm' => 'Forearm',
      'quads' => 'Quads',
      'hamstrings' => 'Hamstrings',
      'glutes' => 'Glutes',
      'calves' => 'Calves',
      'abdomen' => 'Abs',
      'obliques' => 'Obliques',
      'lowerback' => 'Lower back',
      'trapezius' => 'Traps',
      _ => muscleId,
    };

String modeLabelOf(String mode) => switch (mode) {
      'time' => 'Time',
      'distance' => 'Distance',
      _ => 'Reps',
    };

/// Equipment list for the picker's second filter row.
const List<String> kEquipmentFilters = <String>[
  'Barbell',
  'Dumbbell',
  'Machine',
  'Cable',
  'Bodyweight',
  'Band',
  'Kettlebell',
  'Rings',
  'Other',
];

/// Search plus the two chip filters. Pure so the picker behaviour is testable
/// without pumping a sheet.
List<CatalogExercise> filterExercises(
  List<CatalogExercise> all, {
  String query = '',
  String? group,
  String? equipment,
  bool favouritesOnly = false,
  Set<String> favourites = const <String>{},
}) {
  final String q = query.trim().toLowerCase();
  return all.where((CatalogExercise e) {
    if (group != null && !e.muscles.any((String m) => muscleGroupOf(m) == group)) {
      return false;
    }
    if (equipment != null && e.equipment != equipment) return false;
    if (favouritesOnly && !favourites.contains(e.id)) return false;
    if (q.isEmpty) return true;
    final String haystack =
        '${e.name} ${e.primary} ${e.secondary.join(' ')} ${e.equipment}'.toLowerCase();
    return haystack.contains(q);
  }).toList(growable: false);
}
