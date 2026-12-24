// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'json_helpers.dart';

/// The answers typed during setup, saved before the profile is complete.
///
/// It lives under its own storage key and never counts as a configured
/// profile. If Android recreates the activity while the photo picker is open,
/// the app comes back to the same step with the same answers instead of
/// falling through to the profile page.
class OnboardingDraft {
  const OnboardingDraft({
    this.step = 0,
    this.name = '',
    this.photo = '',
    this.goal = '',
    this.unitSystem = 'kg',
    this.sex = 'male',
    this.age = 28,
    this.heightCm = 175,
    this.weightKg = 75,
    this.weeklyGoal = 4,
    this.dailyCalories = 2500,
    this.dailyProtein = 150,
  });

  final int step;
  final String name;

  /// JPEG data URL, same shape as `UserSettings.photo`.
  final String photo;

  /// Empty until the goal step has a choice.
  final String goal;
  final String unitSystem;
  final String sex;
  final int age;
  final double heightCm;
  final double weightKg;
  final int weeklyGoal;
  final int dailyCalories;
  final int dailyProtein;

  bool get hasContent =>
      step > 0 || name.trim().isNotEmpty || photo.isNotEmpty || goal.isNotEmpty;

  factory OnboardingDraft.fromJson(Map<String, dynamic> json) {
    final String unit = jStr(json['unitSystem'], 'kg');
    final String goal = jStr(json['goal']);
    return OnboardingDraft(
      step: jInt(json['step']).clamp(0, 6).toInt(),
      name: jStr(json['name']),
      photo: jStr(json['photo']),
      goal: const <String>{'lose', 'maintain', 'build', 'recomp'}.contains(goal)
          ? goal
          : '',
      unitSystem: unit == 'lb' ? 'lb' : 'kg',
      sex: jStr(json['sex'], 'male') == 'female' ? 'female' : 'male',
      age: jInt(json['age'], 28).clamp(13, 100).toInt(),
      heightCm: jNum(json['heightCm'], 175).clamp(100, 250).toDouble(),
      weightKg: jNum(json['weightKg'], 75).clamp(30, 300).toDouble(),
      weeklyGoal: jInt(json['weeklyGoal'], 4).clamp(1, 7).toInt(),
      dailyCalories: jInt(json['dailyCalories'], 2500).clamp(800, 8000).toInt(),
      dailyProtein: jInt(json['dailyProtein'], 150).clamp(30, 500).toInt(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'step': step,
    'name': name,
    'photo': photo,
    'goal': goal,
    'unitSystem': unitSystem,
    'sex': sex,
    'age': age,
    'heightCm': heightCm,
    'weightKg': weightKg,
    'weeklyGoal': weeklyGoal,
    'dailyCalories': dailyCalories,
    'dailyProtein': dailyProtein,
  };
}
