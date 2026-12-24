// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

/// Reference data for the strength ranking system.
///
/// Data only: lift standards, reference frames, tier boundaries and their
/// explanations. Every formula lives in `frame.dart`, `agefactor.dart`,
/// `strength.dart` and `ranking.dart`, so these numbers can be tuned without
/// touching the maths.
library;

class LiftStandard {
  const LiftStandard({
    required this.id,
    required this.name,
    required this.muscleId,
    required this.maleProficientKg,
    required this.femaleProficientKg,
    required this.aliases,
  });

  final String id;
  final String name;

  /// Muscle region this lift ranks on the body map.
  final String muscleId;

  /// Estimated 1RM at the reference frame that counts as Proficient.
  final double maleProficientKg;
  final double femaleProficientKg;

  /// Normalised exercise names that mean this lift. Matching is exact, so a
  /// dumbbell bench press never borrows the barbell standard.
  final List<String> aliases;

  double proficientKg(String sex) =>
      sex == 'female' ? femaleProficientKg : maleProficientKg;
}

/// The core standards. Order is the order the page lists them in.
const List<LiftStandard> kLiftStandards = <LiftStandard>[
  LiftStandard(
    id: 'bench_press',
    name: 'Bench Press',
    muscleId: 'chest',
    maleProficientKg: 100,
    femaleProficientKg: 50,
    aliases: <String>[
      'bench press',
      'barbell bench press',
      'flat bench press',
      'flat barbell bench press',
      'bb bench press',
    ],
  ),
  LiftStandard(
    id: 'back_squat',
    name: 'Back Squat',
    muscleId: 'quads',
    maleProficientKg: 140,
    femaleProficientKg: 95,
    aliases: <String>[
      'back squat',
      'barbell back squat',
      'barbell squat',
      'barbell full squat',
      'full squat',
      'squat',
      'high bar squat',
      'low bar squat',
    ],
  ),
  LiftStandard(
    id: 'deadlift',
    name: 'Deadlift',
    muscleId: 'hamstrings',
    maleProficientKg: 170,
    femaleProficientKg: 115,
    aliases: <String>[
      'deadlift',
      'barbell deadlift',
      'conventional deadlift',
      'conventional barbell deadlift',
    ],
  ),
  LiftStandard(
    id: 'overhead_press',
    name: 'Overhead Press',
    muscleId: 'shoulders',
    maleProficientKg: 60,
    femaleProficientKg: 35,
    aliases: <String>[
      'overhead press',
      'barbell overhead press',
      'standing overhead press',
      'seated overhead press',
      'barbell seated overhead press',
      'barbell standing overhead press',
      'military press',
      'barbell military press',
      'ohp',
    ],
  ),
  LiftStandard(
    id: 'lateral_raise',
    name: 'Lateral Raise',
    muscleId: 'shoulders',
    maleProficientKg: 16,
    femaleProficientKg: 9,
    aliases: <String>[
      'lateral raise',
      'dumbbell lateral raise',
      'dumbbell lateral raises',
      'side lateral raise',
      'side lateral raises',
      'standing lateral raise',
      'cable lateral raise',
      'machine lateral raise',
      'seated lateral raise',
    ],
  ),
  LiftStandard(
    id: 'dumbbell_shoulder_press',
    name: 'Dumbbell Shoulder Press',
    muscleId: 'shoulders',
    maleProficientKg: 30,
    femaleProficientKg: 18,
    aliases: <String>[
      'dumbbell shoulder press',
      'seated dumbbell shoulder press',
      'dumbbell seated shoulder press',
      'dumbbell overhead press',
      'seated dumbbell press',
      'dumbbell press',
      'arnold press',
      'dumbbell arnold press',
    ],
  ),
  LiftStandard(
    id: 'barbell_row',
    name: 'Barbell Row',
    muscleId: 'back',
    maleProficientKg: 90,
    femaleProficientKg: 55,
    aliases: <String>[
      'barbell row',
      'barbell bent over row',
      'bent over row',
      'bent-over row',
      'bent over barbell row',
      'pendlay row',
      'barbell pendlay row',
    ],
  ),
  LiftStandard(
    id: 'barbell_curl',
    name: 'Barbell Curl',
    muscleId: 'biceps',
    maleProficientKg: 45,
    femaleProficientKg: 25,
    aliases: <String>[
      'barbell curl',
      'standing barbell curl',
      'barbell biceps curl',
      'wide-grip barbell curl',
      'wide grip barbell curl',
      'ez bar curl',
      'ez-bar curl',
    ],
  ),
  LiftStandard(
    id: 'wrist_curl',
    name: 'Wrist Curl',
    muscleId: 'forearm',
    maleProficientKg: 32,
    femaleProficientKg: 18,
    aliases: <String>[
      'wrist curl',
      'barbell wrist curl',
      'dumbbell wrist curl',
      'seated wrist curl',
      'reverse wrist curl',
      'forearm curl',
      'wrist extension',
      'barbell wrist extension',
    ],
  ),
  LiftStandard(
    id: 'triceps_pushdown',
    name: 'Triceps Pushdown',
    muscleId: 'triceps',
    maleProficientKg: 70,
    femaleProficientKg: 40,
    aliases: <String>[
      'triceps pushdown',
      'tricep pushdown',
      'cable pushdown',
      'cable triceps pushdown',
      'rope pushdown',
      'rope tricep pushdown',
      'v-bar triceps pushdown',
      'v bar triceps pushdown',
    ],
  ),
  LiftStandard(
    id: 'hip_thrust',
    name: 'Hip Thrust',
    muscleId: 'glutes',
    maleProficientKg: 160,
    femaleProficientKg: 110,
    aliases: <String>[
      'hip thrust',
      'barbell hip thrust',
      'barbell hip thruster',
      'hip thruster',
    ],
  ),
  LiftStandard(
    id: 'standing_calf_raise',
    name: 'Standing Calf Raise',
    muscleId: 'calves',
    maleProficientKg: 120,
    femaleProficientKg: 75,
    aliases: <String>[
      'standing calf raise',
      'barbell standing calf raise',
      'lever standing calf raise',
      'leverage machine standing calf raise',
      'machine standing calf raise',
      'smith calf raise',
      'smith machine calf raise',
      'bodyweight standing calf raise',
      'calf raise',
    ],
  ),
  LiftStandard(
    id: 'cable_crunch',
    name: 'Cable Crunch',
    muscleId: 'abdomen',
    maleProficientKg: 60,
    femaleProficientKg: 35,
    aliases: <String>[
      'cable crunch',
      'cable kneeling crunch',
      'kneeling cable crunch',
      'kneeling cable crunches',
      'cable ab crunch',
    ],
  ),
];

LiftStandard? liftStandardById(String id) {
  for (final LiftStandard lift in kLiftStandards) {
    if (lift.id == id) return lift;
  }
  return null;
}

/// Muscle regions that carry a ranking, in display order.
///
/// The forearms are ranked too: wrist curls set the rank directly, and the
/// biceps, triceps and pulling lifts carry a share of their own index into it.
const List<String> kRankedMuscleIds = <String>[
  'chest',
  'back',
  'shoulders',
  'biceps',
  'triceps',
  'forearm',
  'abdomen',
  'quads',
  'hamstrings',
  'glutes',
  'calves',
];

/// Reference frames used for the reference score. Age factor is 1.0.
const double kReferenceMaleWeightKg = 80;
const double kReferenceMaleHeightCm = 178;
const double kReferenceFemaleWeightKg = 60;
const double kReferenceFemaleHeightCm = 165;

class StrengthTier {
  const StrengthTier({
    required this.id,
    required this.label,
    required this.startIndex,
    required this.meaning,
  });

  final String id;
  final String label;

  /// Lowest index inside this tier.
  final double startIndex;

  /// Explanatory copy only. The index alone decides a tier.
  final String meaning;
}

/// Ascending tiers. Every tier except the last owns three equal sub-levels.
const List<StrengthTier> kStrengthTiers = <StrengthTier>[
  StrengthTier(
    id: 'untrained',
    label: 'Untrained',
    startIndex: 0,
    meaning: 'No stable strength base yet. The first weeks of lifting leave '
        'this tier.',
  ),
  StrengthTier(
    id: 'novice',
    label: 'Novice',
    startIndex: 40,
    meaning: 'About 0 to 6 months of consistent training. Fast weekly gains, '
        'technique still forming.',
  ),
  StrengthTier(
    id: 'intermediate',
    label: 'Intermediate',
    startIndex: 70,
    meaning: 'About 6 months to 1.5 years. Solid technique, gains come '
        'monthly.',
  ),
  StrengthTier(
    id: 'proficient',
    label: 'Proficient',
    startIndex: 100,
    meaning: 'About 1.5 to 3 years of well-programmed training. Strong by any '
        'gym standard. The system\'s reference point.',
  ),
  StrengthTier(
    id: 'advanced',
    label: 'Advanced',
    startIndex: 130,
    meaning: 'About 3 to 6 years. Top 5 to 10% of regular lifters. Slow, '
        'structured progress.',
  ),
  StrengthTier(
    id: 'elite',
    label: 'Elite',
    startIndex: 165,
    meaning: '5 to 10+ years. Competitive-level strength, top 1 to 2%.',
  ),
  StrengthTier(
    id: 'world_class',
    label: 'World Class',
    startIndex: 205,
    meaning: 'National or international competitive level.',
  ),
  StrengthTier(
    id: 'olympian',
    label: 'Olympian',
    startIndex: 250,
    meaning: 'Record territory. Almost nobody reaches it.',
  ),
];

/// The top tier has no tier above it, so its three sub-levels use the same
/// 45-point width as the band that leads into it (205 to 250).
const double kTopTierBand = 45;

/// Boer lean-mass clamps and the reps cap used by every estimate.
const double kMinLeanRatio = 0.30;
const double kMaxLeanRatio = 0.95;
const int kRepsCap = 10;
