// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

class FoodMeasure {
  const FoodMeasure({required this.label, required this.gramWeight});

  final String label;
  final double gramWeight;
}

class FoodResult {
  const FoodResult({
    required this.name,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatsPer100g,
    required this.sodiumPer100g,
    required this.measures,
    this.source,
  });

  final String name;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatsPer100g;
  final double sodiumPer100g;
  final List<FoodMeasure> measures;
  final String? source;

  String get sourceLabel {
    final String value = (source ?? '').trim();
    return value.isEmpty ? 'Database' : value;
  }

  /// Exact maths used by the web app's `handleAdd`:
  /// grams = amount (for 'grams') or amount * measure.gramWeight,
  /// then each nutrient is `per100g / 100 * grams`.
  double gramsFor(String amountType, double amount) {
    if (amountType == 'grams') return amount;
    final FoodMeasure? measure = measureFor(amountType);
    // An unknown portion is an error, not 100 g per unit.
    return (measure?.gramWeight ?? 0) * amount;
  }

  /// How many of [measure] equal the current portion. 70 g switched to the
  /// 100 g portion is 0.7, not 70.
  double quantityFor(
    FoodMeasure measure, {
    required String fromType,
    required double fromAmount,
  }) {
    if (measure.gramWeight <= 0) return 0;
    return gramsFor(fromType, fromAmount) / measure.gramWeight;
  }

  /// The portion a person normally logs: one egg, one slice, one cup or one
  /// serving. It returns 100 g only when the source has no other portion.
  FoodMeasure get primaryMeasure {
    for (final FoodMeasure measure in measures) {
      if (measure.gramWeight > 0 &&
          (measure.gramWeight - 100).abs() > 0.01) {
        return measure;
      }
    }
    for (final FoodMeasure measure in measures) {
      if ((measure.gramWeight - 100).abs() <= 0.01) return measure;
    }
    return const FoodMeasure(label: '100 g', gramWeight: 100);
  }

  FoodMeasure? measureFor(String label) {
    for (final FoodMeasure measure in measures) {
      if (measure.label == label) return measure;
    }
    // "100 g" and "100g" are the same portion. Sources use both spellings.
    if (label.toLowerCase().replaceAll(' ', '') == '100g') {
      return const FoodMeasure(label: '100 g', gramWeight: 100);
    }
    return null;
  }

  /// Nutrients for the given portion, rounded the way both add flows rounded.
  NutrientSlice nutrientsFor(String amountType, double amount) {
    final double grams = gramsFor(amountType, amount);
    final double ratio = grams / 100;
    return NutrientSlice(
      calories: caloriesPer100g * ratio,
      protein: proteinPer100g * ratio,
      carbs: carbsPer100g * ratio,
      fats: fatsPer100g * ratio,
      sodium: sodiumPer100g * ratio,
    );
  }
}

class NutrientSlice {
  const NutrientSlice({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
    required this.sodium,
  });

  final double calories;
  final double protein;
  final double carbs;
  final double fats;
  final double sodium;
}
