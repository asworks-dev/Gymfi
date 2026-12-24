// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import '../util/heat_tone.dart';
import '../util/units.dart';
import 'goal_phase.dart';
import 'json_helpers.dart';

class UserSettings {
  const UserSettings({
    this.dailyCalories = 2500,
    this.dailyProtein = 150,
    this.name = '',
    this.photo = '',
    this.handle = '',
    this.badge = 'blue',
    this.banner = '',
    this.unitSystem = 'kg',
    this.sex = 'male',
    this.age = 28,
    this.heightCm = 175,
    this.weightKg = 75,
    this.weeklyGoal = 4,
    this.goal = 'maintain',
    this.onboardingComplete = false,
    this.heatTone = 'green',
    this.photosCollapsed = false,
    this.goalPhases = const <GoalPhase>[],
    this.routineConfigured = false,
  });

  final int dailyCalories;
  final int dailyProtein;
  final String name;

  /// JPEG data URL, chosen on the onboarding photo page. Empty when skipped.
  final String photo;

  /// Profile handle without the `@`. Empty falls back to a name-based handle.
  final String handle;

  /// Seal badge shown next to the name: `gold`, `blue` or `green`.
  final String badge;

  /// JPEG data URL for the cover banner. Empty shows the branded gradient.
  final String banner;

  /// `kg` or `lb`. Canonical measurements stay metric.
  final String unitSystem;
  final String sex;
  final int age;
  final double heightCm;
  final double weightKg;
  final int weeklyGoal;

  /// `lose`, `maintain`, `build` or `recomp`.
  final String goal;

  /// Lets Skip finish onboarding without inventing a name.
  final bool onboardingComplete;

  /// Colour ramp for the activity grid and the muscle map: `green`, `blue` or
  /// `gray`.
  final String heatTone;

  /// True when the Stats page hides the progress-photo section. The choice is
  /// saved with the profile so it survives a restart.
  final bool photosCollapsed;

  /// Every goal phase, oldest first. Empty on a profile saved before phases
  /// existed; the app then treats [goal] as one phase and writes the list the
  /// first time the goal changes.
  final List<GoalPhase> goalPhases;

  /// True once the user has set or cleared the week routine. A cleared routine
  /// must not be rebuilt on the next launch.
  final bool routineConfigured;

  bool get isConfigured => onboardingComplete || name.trim().isNotEmpty;

  String get unit => unitLabel(unitSystem);

  UserSettings copyWith({
    int? dailyCalories,
    int? dailyProtein,
    String? name,
    String? photo,
    String? handle,
    String? badge,
    String? banner,
    String? unitSystem,
    String? sex,
    int? age,
    double? heightCm,
    double? weightKg,
    int? weeklyGoal,
    String? goal,
    bool? onboardingComplete,
    String? heatTone,
    bool? photosCollapsed,
    List<GoalPhase>? goalPhases,
    bool? routineConfigured,
  }) {
    return UserSettings(
      dailyCalories: dailyCalories ?? this.dailyCalories,
      dailyProtein: dailyProtein ?? this.dailyProtein,
      name: name ?? this.name,
      photo: photo ?? this.photo,
      handle: handle ?? this.handle,
      badge: badge ?? this.badge,
      banner: banner ?? this.banner,
      unitSystem: unitSystem ?? this.unitSystem,
      sex: sex ?? this.sex,
      age: age ?? this.age,
      heightCm: heightCm ?? this.heightCm,
      weightKg: weightKg ?? this.weightKg,
      weeklyGoal: weeklyGoal ?? this.weeklyGoal,
      goal: goal ?? this.goal,
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      heatTone: heatTone ?? this.heatTone,
      photosCollapsed: photosCollapsed ?? this.photosCollapsed,
      goalPhases: goalPhases ?? this.goalPhases,
      routineConfigured: routineConfigured ?? this.routineConfigured,
    );
  }

  factory UserSettings.fromJson(Map<String, dynamic> json) {
    final String sex = jStr(json['sex'], 'male') == 'female'
        ? 'female'
        : 'male';
    final String goal = switch (jStr(json['goal'], 'maintain')) {
      'lose' => 'lose',
      'build' => 'build',
      'recomp' => 'recomp',
      _ => 'maintain',
    };
    final String rawBadge = jStr(json['badge'], 'blue');
    return UserSettings(
      dailyCalories: jInt(json['dailyCalories'], 2500),
      dailyProtein: jInt(json['dailyProtein'], 150),
      name: jStr(json['name']),
      photo: jStr(json['photo']),
      handle: jStr(json['handle']),
      badge: <String>{'gold', 'blue', 'green'}.contains(rawBadge)
          ? rawBadge
          : 'blue',
      banner: jStr(json['banner']),
      unitSystem: normaliseUnit(jStr(json['unitSystem'], 'kg')),
      sex: sex,
      age: jInt(json['age'], 28).clamp(13, 100).toInt(),
      heightCm: jNum(json['heightCm'], 175).clamp(100, 250).toDouble(),
      weightKg: jNum(json['weightKg'], 75).clamp(30, 300).toDouble(),
      weeklyGoal: jInt(json['weeklyGoal'], 4).clamp(1, 7).toInt(),
      goal: goal,
      onboardingComplete: jBool(json['onboardingComplete']),
      heatTone: normaliseHeatTone(jStr(json['heatTone'], 'green')),
      photosCollapsed: jBool(json['photosCollapsed']),
      goalPhases: <GoalPhase>[
        for (final Map<String, dynamic> item in jMapList(json['goalPhases']))
          if (jStr(item['startDate']).isNotEmpty) GoalPhase.fromJson(item),
      ],
      routineConfigured: jBool(json['routineConfigured']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'dailyCalories': dailyCalories,
    'dailyProtein': dailyProtein,
    'name': name,
    'photo': photo,
    'handle': handle,
    'badge': badge,
    'banner': banner,
    'unitSystem': unitSystem,
    'sex': sex,
    'age': age,
    'heightCm': heightCm,
    'weightKg': weightKg,
    'weeklyGoal': weeklyGoal,
    'goal': goal,
    'onboardingComplete': onboardingComplete,
    'heatTone': heatTone,
    'photosCollapsed': photosCollapsed,
    'goalPhases': <Map<String, dynamic>>[
      for (final GoalPhase phase in goalPhases) phase.toJson(),
    ],
    'routineConfigured': routineConfigured,
  };
}
