// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

/// Canonical body measurements and display conversions.
///
/// Everything is stored in metric (`cm`, `kg`); only the UI converts. This is
/// what lets Settings switch between kilograms and pounds without rewriting
/// old weigh-ins.
library;

const double _kgPerLb = 0.45359237;

/// Accepts `kg`, `lb`, `lbs` and returns the canonical display code.
String normaliseUnit(String unit) =>
    unit.trim().toLowerCase().startsWith('lb') ? 'lb' : 'kg';

String unitLabel(String unit) => normaliseUnit(unit);

/// The label a saved exercise keeps: `kg` or `lbs`. Accepting only `lbs` on
/// read used to turn every imperial exercise into kilograms on reload.
String canonicalWeightUnit(String unit) =>
    normaliseUnit(unit) == 'lb' ? 'lbs' : 'kg';

double toKg(double value, String unit) =>
    normaliseUnit(unit) == 'lb' ? value * _kgPerLb : value;

double fromKg(double kg, String unit) =>
    normaliseUnit(unit) == 'lb' ? kg / _kgPerLb : kg;

String trimNumber(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : value.toStringAsFixed(1);

String formatWeight(double kg, String unit) =>
    '${trimNumber(fromKg(kg, unit))} ${unitLabel(unit)}';

/// `175 cm` in metric, `5′9″` in imperial.
String formatHeight(double cm, String unit) {
  if (normaliseUnit(unit) == 'kg') return '${cm.round()} cm';
  final double totalInches = cm / 2.54;
  final int feet = totalInches ~/ 12;
  int inches = (totalInches - feet * 12).round();
  if (inches >= 12) return '${feet + 1}′0″';
  return '$feet′$inches″';
}

String goalLabel(String goal) => switch (goal) {
      'lose' => 'Lose fat',
      'build' => 'Build muscle',
      'recomp' => 'Recomposition',
      _ => 'Maintain',
    };

String goalBlurb(String goal) => switch (goal) {
      'lose' => 'A leaner, lighter you',
      'build' => 'Add size and strength',
      'recomp' => 'Leaner and stronger at once',
      _ => 'Keep the current build',
    };

/// The one-word name a goal phase is labelled with on the trend and on the
/// share card.
String goalShortLabel(String goal) => switch (goal) {
      'lose' => 'Cut',
      'build' => 'Bulk',
      'recomp' => 'Recomp',
      _ => 'Maintain',
    };

String sexLabel(String sex) => sex == 'female' ? 'Female' : 'Male';

/// A simple starting point, not a prescription. Rounded to 50 kcal so the
/// number reads like a target rather than a lab result.
int suggestedCalories(double weightKg, String goal) {
  final double perKg = switch (goal) {
    'lose' => 26,
    'build' => 34,
    // Recomposition sits just under maintenance: a small deficit leaves room
    // to add muscle while the fat comes off.
    'recomp' => 28,
    _ => 30,
  };
  final int raw = (weightKg * perKg).round();
  final int rounded = ((raw / 50).round() * 50).clamp(1200, 6000);
  return rounded;
}

int suggestedProtein(double weightKg, String goal) {
  final double perKg = goal == 'lose' || goal == 'recomp' ? 2.0 : 1.8;
  return (weightKg * perKg).round().clamp(60, 300);
}
