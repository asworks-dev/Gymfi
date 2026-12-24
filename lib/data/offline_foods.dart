// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import '../models/food_result.dart';

/// A small, fixed pack of common foods. Search uses it when every online source
/// fails, so a gym with poor signal can still log the basics.
const List<FoodResult> kOfflineFoods = <FoodResult>[
  FoodResult(
    name: 'Chicken breast, cooked',
    caloriesPer100g: 165,
    proteinPer100g: 31,
    carbsPer100g: 0,
    fatsPer100g: 3.6,
    sodiumPer100g: 74,
    measures: <FoodMeasure>[FoodMeasure(label: '100g', gramWeight: 100)],
    source: 'Offline',
  ),
  FoodResult(
    name: 'White rice, cooked',
    caloriesPer100g: 130,
    proteinPer100g: 2.7,
    carbsPer100g: 28,
    fatsPer100g: 0.3,
    sodiumPer100g: 1,
    measures: <FoodMeasure>[FoodMeasure(label: '100g', gramWeight: 100)],
    source: 'Offline',
  ),
  FoodResult(
    name: 'Whole egg',
    caloriesPer100g: 155,
    proteinPer100g: 13,
    carbsPer100g: 1.1,
    fatsPer100g: 11,
    sodiumPer100g: 124,
    measures: <FoodMeasure>[
      FoodMeasure(label: 'egg', gramWeight: 50),
      FoodMeasure(label: '100g', gramWeight: 100),
    ],
    source: 'Offline',
  ),
  FoodResult(
    name: 'Rolled oats',
    caloriesPer100g: 389,
    proteinPer100g: 16.9,
    carbsPer100g: 66.3,
    fatsPer100g: 6.9,
    sodiumPer100g: 2,
    measures: <FoodMeasure>[FoodMeasure(label: '100g', gramWeight: 100)],
    source: 'Offline',
  ),
  FoodResult(
    name: 'Banana',
    caloriesPer100g: 89,
    proteinPer100g: 1.1,
    carbsPer100g: 22.8,
    fatsPer100g: 0.3,
    sodiumPer100g: 1,
    measures: <FoodMeasure>[
      FoodMeasure(label: 'banana', gramWeight: 118),
      FoodMeasure(label: '100g', gramWeight: 100),
    ],
    source: 'Offline',
  ),
  FoodResult(
    name: 'Milk, 2%',
    caloriesPer100g: 50,
    proteinPer100g: 3.3,
    carbsPer100g: 4.8,
    fatsPer100g: 2,
    sodiumPer100g: 44,
    measures: <FoodMeasure>[
      FoodMeasure(label: 'cup', gramWeight: 244),
      FoodMeasure(label: '100g', gramWeight: 100),
    ],
    source: 'Offline',
  ),
  FoodResult(
    name: 'Greek yogurt, plain',
    caloriesPer100g: 59,
    proteinPer100g: 10,
    carbsPer100g: 3.6,
    fatsPer100g: 0.4,
    sodiumPer100g: 36,
    measures: <FoodMeasure>[FoodMeasure(label: '100g', gramWeight: 100)],
    source: 'Offline',
  ),
  FoodResult(
    name: 'Tuna, canned in water',
    caloriesPer100g: 116,
    proteinPer100g: 26,
    carbsPer100g: 0,
    fatsPer100g: 0.8,
    sodiumPer100g: 247,
    measures: <FoodMeasure>[FoodMeasure(label: '100g', gramWeight: 100)],
    source: 'Offline',
  ),
  FoodResult(
    name: 'Potato, boiled',
    caloriesPer100g: 87,
    proteinPer100g: 1.9,
    carbsPer100g: 20,
    fatsPer100g: 0.1,
    sodiumPer100g: 4,
    measures: <FoodMeasure>[FoodMeasure(label: '100g', gramWeight: 100)],
    source: 'Offline',
  ),
  FoodResult(
    name: 'Whole wheat bread',
    caloriesPer100g: 247,
    proteinPer100g: 13,
    carbsPer100g: 41,
    fatsPer100g: 3.4,
    sodiumPer100g: 400,
    measures: <FoodMeasure>[
      FoodMeasure(label: 'slice', gramWeight: 28),
      FoodMeasure(label: '100g', gramWeight: 100),
    ],
    source: 'Offline',
  ),
];

/// Matches the offline pack by name. Returns at most five foods.
List<FoodResult> searchOfflineFoods(String query) {
  final String q = query.trim().toLowerCase();
  if (q.length < 2) return const <FoodResult>[];
  return kOfflineFoods
      .where((FoodResult food) => food.name.toLowerCase().contains(q))
      .take(5)
      .toList(growable: false);
}
