// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import '../models/user_settings.dart';

/// A validated view of the body numbers the ranking needs.
///
/// The page never asks for these values itself: they live in Settings, and
/// [issues] names the ones that are missing or out of range so the UI can link
/// back there.
class StrengthProfile {
  const StrengthProfile({
    required this.sex,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.issues,
  });

  final String sex;
  final int age;
  final double heightCm;
  final double weightKg;

  /// Field names, e.g. `age` or `bodyweight`. Empty when the profile is valid.
  final List<String> issues;

  bool get isValid => issues.isEmpty;

  String get missingLabel => issues
      .map((String issue) => switch (issue) {
            'sex' => 'sex',
            'age' => 'age',
            'height' => 'height',
            'bodyweight' => 'bodyweight',
            _ => issue,
          })
      .join(', ');
}

/// Reads the profile from Settings and checks the range the formulas expect.
/// The stored defaults are valid, so this only fires on corrupt or legacy data.
StrengthProfile strengthProfileFrom(UserSettings settings) {
  final List<String> issues = <String>[];
  final String sex = settings.sex == 'female' ? 'female' : settings.sex == 'male' ? 'male' : '';
  if (sex.isEmpty) issues.add('sex');
  if (settings.age < 13 || settings.age > 100) issues.add('age');
  if (settings.heightCm < 100 || settings.heightCm > 250) issues.add('height');
  if (settings.weightKg < 30 || settings.weightKg > 300) issues.add('bodyweight');
  return StrengthProfile(
    sex: sex.isEmpty ? 'male' : sex,
    age: settings.age.clamp(1, 120),
    heightCm: settings.heightCm <= 0 ? 0 : settings.heightCm,
    weightKg: settings.weightKg <= 0 ? 0 : settings.weightKg,
    issues: List<String>.unmodifiable(issues),
  );
}

/// Short copy for the Settings prompt. No formulas, only what is missing.
String strengthProfilePrompt(StrengthProfile profile) =>
    'Add your ${profile.missingLabel} in Settings to unlock your strength rank.';
