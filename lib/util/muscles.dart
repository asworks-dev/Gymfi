// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

/// Muscle regions used by the body heat map.
///
/// This port has free-text exercises instead of the reference catalogue, so the
/// primary muscle (and up to two secondaries) is inferred from the exercise
/// name. Anything unmatched stays out of the map rather than guessing.
class Muscle {
  const Muscle(this.id, this.label, this.weeklyTarget);

  final String id;
  final String label;

  /// Working sets per week that count as "fully trained" for this muscle.
  final double weeklyTarget;
}

const List<Muscle> kMuscles = <Muscle>[
  Muscle('chest', 'Chest', 10),
  Muscle('back', 'Back', 10),
  Muscle('shoulders', 'Shoulders', 8),
  Muscle('biceps', 'Biceps', 6),
  Muscle('triceps', 'Triceps', 6),
  Muscle('forearm', 'Forearms', 4),
  Muscle('quads', 'Quads', 10),
  Muscle('hamstrings', 'Hamstrings', 8),
  Muscle('glutes', 'Glutes', 8),
  Muscle('calves', 'Calves', 6),
  Muscle('abdomen', 'Abs', 8),
  Muscle('obliques', 'Obliques', 4),
  Muscle('lowerback', 'Lower back', 6),
  Muscle('trapezius', 'Traps', 6),
];

Muscle? muscleById(String id) {
  for (final Muscle muscle in kMuscles) {
    if (muscle.id == id) return muscle;
  }
  return null;
}

/// Regions that share one rank.
///
/// The back is one movement, so its mark shows the lats, the lower back and the
/// traps together. The abs are one block, so their mark includes the obliques.
const Map<String, List<String>> kMuscleRankGroups = <String, List<String>>{
  'back': <String>['back', 'lowerback', 'trapezius'],
  'abdomen': <String>['abdomen', 'obliques'],
};

/// Every body region that lights up for [muscleId].
List<String> rankGroupIds(String muscleId) =>
    kMuscleRankGroups[muscleId] ?? <String>[muscleId];

/// How much of another lift's index reaches the forearms.
///
/// The grip works hard in every curl, in triceps work and in the pulling lifts,
/// so those lifts carry a share of their own index into the forearm rank. A
/// share below 1 keeps a direct wrist-curl PR in front of borrowed strength.
const Map<String, double> kForearmCarry = <String, double>{
  'biceps': 0.70,
  'triceps': 0.55,
  'back': 0.65,
  'hamstrings': 0.55,
};

/// The ranked muscle that owns [regionId] on the body map: tapping the lower
/// back or the traps opens the Back rank, tapping the obliques opens the Abs.
String rankedRegionOwner(String regionId) {
  for (final MapEntry<String, List<String>> entry in kMuscleRankGroups.entries) {
    if (entry.value.contains(regionId)) return entry.key;
  }
  return regionId;
}

/// Ordered: the first match is the primary mover, later matches are treated as
/// secondary and receive half the sets.
const List<(String, List<String>)> _rules = <(String, List<String>)>[
  ('chest', <String>['bench', 'chest', 'pec', 'fly', 'push-up', 'pushup', 'dip']),
  ('triceps', <String>['tricep', 'skull', 'pushdown', 'close-grip', 'overhead extension']),
  ('back', <String>['row', 'pulldown', 'pull-down', 'pull up', 'pull-up', 'pullup', 'lat ', 'lat-', 'deadlift', 'chin-up', 'chin up']),
  ('lowerback', <String>['back extension', 'hyperextension', 'good morning', 'lower back']),
  ('trapezius', <String>['shrug', 'trap', 'upright row']),
  ('shoulders', <String>['shoulder', 'overhead press', 'ohp', 'lateral raise', 'front raise', 'arnold', 'delt']),
  ('biceps', <String>['curl', 'bicep']),
  ('forearm', <String>['wrist', 'forearm']),
  ('quads', <String>['squat', 'leg press', 'lunge', 'leg extension', 'hack', 'step up']),
  ('hamstrings', <String>['romanian', 'rdl', 'leg curl', 'hamstring', 'nordic']),
  ('glutes', <String>['hip thrust', 'glute', 'kickback', 'bridge']),
  ('calves', <String>['calf', 'calve']),
  ('obliques', <String>['twist', 'side bend', 'woodchop', 'oblique']),
  ('abdomen', <String>['crunch', 'plank', 'sit-up', 'situp', 'abs', 'leg raise']),
];

/// Primary muscle followed by up to two secondaries.
List<String> musclesForExercise(String name) {
  final String haystack = name.toLowerCase();
  final List<String> hits = <String>[
    for (final (String id, List<String> words) in _rules)
      if (words.any(haystack.contains)) id,
  ];
  if (hits.isEmpty) return const <String>[];
  return hits.take(3).toList(growable: false);
}
