// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/food_result.dart';

FoodResult _food() => const FoodResult(
  name: 'Chicken',
  caloriesPer100g: 165,
  proteinPer100g: 31,
  carbsPer100g: 0,
  fatsPer100g: 3.6,
  sodiumPer100g: 74,
  measures: <FoodMeasure>[
    FoodMeasure(label: '100g', gramWeight: 100),
    FoodMeasure(label: 'Large Piece', gramWeight: 50),
    FoodMeasure(label: 'Serving (30 g)', gramWeight: 30),
  ],
  source: 'USDA',
);

const FoodResult _honey = FoodResult(
  name: 'Honey',
  caloriesPer100g: 304,
  proteinPer100g: 0.3,
  carbsPer100g: 82.4,
  fatsPer100g: 0,
  sodiumPer100g: 4,
  measures: <FoodMeasure>[
    FoodMeasure(label: '100 g', gramWeight: 100),
    FoodMeasure(label: 'Tablespoon', gramWeight: 21),
    FoodMeasure(label: 'Teaspoon', gramWeight: 7),
    FoodMeasure(label: 'Coffee Spoon', gramWeight: 3),
  ],
  source: 'USDA',
);

const FoodResult _rice = FoodResult(
  name: 'Cooked white rice',
  caloriesPer100g: 130,
  proteinPer100g: 2.7,
  carbsPer100g: 28.2,
  fatsPer100g: 0.3,
  sodiumPer100g: 1,
  measures: <FoodMeasure>[
    FoodMeasure(label: '100 g', gramWeight: 100),
    FoodMeasure(label: 'Cup', gramWeight: 158),
  ],
  source: 'USDA',
);

const FoodResult _milk = FoodResult(
  name: 'Milk',
  caloriesPer100g: 50,
  proteinPer100g: 3.3,
  carbsPer100g: 4.8,
  fatsPer100g: 2,
  sodiumPer100g: 44,
  measures: <FoodMeasure>[
    FoodMeasure(label: '100 g', gramWeight: 100),
    FoodMeasure(label: 'Cup', gramWeight: 244),
    FoodMeasure(label: 'Tablespoon', gramWeight: 15),
    FoodMeasure(label: 'Teaspoon', gramWeight: 5),
  ],
  source: 'USDA',
);

void main() {
  group('FoodResult portions', () {
    test('grams mode uses the amount directly', () {
      expect(_food().gramsFor('grams', 150), 150);
    });

    test('a portion switch keeps the grams, not the old number', () {
      // 70 g is 0.7 of the 100 g portion. The old sheet turned it into 100
      // portions, which meant 10,000 g.
      expect(
        _food().quantityFor(
          const FoodMeasure(label: '100 g', gramWeight: 100),
          fromType: 'grams',
          fromAmount: 70,
        ),
        closeTo(0.7, 0.0001),
      );
      expect(
        _food().quantityFor(
          const FoodMeasure(label: 'Large Piece', gramWeight: 50),
          fromType: 'grams',
          fromAmount: 70,
        ),
        closeTo(1.4, 0.0001),
      );
    });

    test('measure mode multiplies the measure weight', () {
      expect(_food().gramsFor('Large Piece', 2), 100);
      expect(_food().gramsFor('Serving (30 g)', 3), 90);
    });

    test('unknown measures are rejected, not read as 100 g', () {
      expect(_food().gramsFor('Mystery Scoop', 2), 0);
      expect(_food().measureFor('Mystery Scoop'), isNull);
    });

    test('nutrients scale from per 100 g values', () {
      final NutrientSlice slice = _food().nutrientsFor('grams', 200);
      expect(slice.calories, closeTo(330, 0.001));
      expect(slice.protein, closeTo(62, 0.001));
      expect(slice.fats, closeTo(7.2, 0.001));
      expect(slice.sodium, closeTo(148, 0.001));
    });

    test('measure based nutrients match the equivalent gram amount', () {
      final NutrientSlice byPiece = _food().nutrientsFor('Large Piece', 2);
      final NutrientSlice byGrams = _food().nutrientsFor('grams', 100);
      expect(byPiece.calories, closeTo(byGrams.calories, 0.001));
      expect(byPiece.protein, closeTo(byGrams.protein, 0.001));
    });

    test('zero amounts produce zero nutrients', () {
      final NutrientSlice slice = _food().nutrientsFor('grams', 0);
      expect(slice.calories, 0);
      expect(slice.protein, 0);
    });
  });

  group('cup and spoon measures', () {
    test('100 g is the base amount, not 100 times the base', () {
      final NutrientSlice slice = _rice.nutrientsFor('100 g', 1);
      expect(slice.calories, closeTo(130, 0.001));
      expect(slice.carbs, closeTo(28.2, 0.001));
    });

    test('honey converts tablespoons and both spoons', () {
      expect(_honey.gramsFor('Tablespoon', 1), 21);
      expect(_honey.gramsFor('Teaspoon', 1), 7);
      expect(_honey.gramsFor('Coffee Spoon', 1), 3);
      expect(
        _honey.nutrientsFor('Tablespoon', 1).calories,
        closeTo(63.84, 0.001),
      );
      expect(
        _honey.nutrientsFor('Teaspoon', 1).calories,
        closeTo(21.28, 0.001),
      );
      expect(
        _honey.nutrientsFor('Coffee Spoon', 1).calories,
        closeTo(9.12, 0.001),
      );
    });

    test('rice cup and milk cup use their own gram weights', () {
      expect(_rice.gramsFor('Cup', 1), 158);
      expect(_rice.nutrientsFor('Cup', 1).calories, closeTo(205.4, 0.001));
      expect(_milk.gramsFor('Cup', 1), 244);
      expect(_milk.nutrientsFor('Cup', 1).calories, closeTo(122, 0.001));
    });

    test('a cup and its grams give the same macros', () {
      final NutrientSlice byCup = _milk.nutrientsFor('Cup', 1);
      final NutrientSlice byGrams = _milk.nutrientsFor('grams', 244);
      expect(byCup.calories, closeTo(byGrams.calories, 0.001));
      expect(byCup.protein, closeTo(byGrams.protein, 0.001));
    });
  });

  group('primary portion', () {
    const FoodResult egg = FoodResult(
      name: 'Whole egg',
      caloriesPer100g: 155,
      proteinPer100g: 13,
      carbsPer100g: 1.1,
      fatsPer100g: 11,
      sodiumPer100g: 124,
      measures: <FoodMeasure>[
        FoodMeasure(label: '100g', gramWeight: 100),
        FoodMeasure(label: 'Large Piece', gramWeight: 50),
        FoodMeasure(label: 'Medium Piece', gramWeight: 44),
      ],
      source: 'USDA',
    );

    test('an egg opens on one large piece, not 100 g', () {
      expect(egg.primaryMeasure.label, 'Large Piece');
      final NutrientSlice slice = egg.nutrientsFor(
        egg.primaryMeasure.label,
        1,
      );
      expect(slice.calories, closeTo(77.5, 0.001));
      expect(slice.protein, closeTo(6.5, 0.001));
    });

    test('honey opens on a tablespoon', () {
      expect(_honey.primaryMeasure.label, 'Tablespoon');
      expect(
        _honey.nutrientsFor(_honey.primaryMeasure.label, 1).calories,
        closeTo(63.84, 0.001),
      );
    });

    test('a food with no other portion falls back to 100 g', () {
      const FoodResult gramsOnly = FoodResult(
        name: 'Chicken',
        caloriesPer100g: 165,
        proteinPer100g: 31,
        carbsPer100g: 0,
        fatsPer100g: 3.6,
        sodiumPer100g: 74,
        measures: <FoodMeasure>[FoodMeasure(label: '100g', gramWeight: 100)],
        source: 'USDA',
      );
      expect(gramsOnly.primaryMeasure.label, '100g');
      expect(
        gramsOnly.nutrientsFor(gramsOnly.primaryMeasure.label, 1).calories,
        closeTo(165, 0.001),
      );
    });

    test('100g and 100 g resolve to the same 100 g portion', () {
      expect(_honey.measureFor('100g')!.gramWeight, 100);
      expect(_honey.measureFor('100 g')!.gramWeight, 100);
      expect(_honey.gramsFor('100 g', 1), 100);
      expect(_honey.gramsFor('100g', 1), 100);
    });
  });

  group('MacroTotals', () {
    test('sums every macro across entries', () {
      const FoodEntry first = FoodEntry(
        id: '1',
        name: 'Oats',
        calories: 300,
        protein: 10,
        carbs: 54,
        fats: 6,
        sodium: 2,
        amount: 80,
        amountType: 'grams',
        timestamp: 0,
      );
      const FoodEntry second = FoodEntry(
        id: '2',
        name: 'Whey',
        calories: 120,
        protein: 24,
        carbs: 3,
        fats: 1,
        sodium: 80,
        amount: 1,
        amountType: 'Scoop',
        timestamp: 0,
      );
      final MacroTotals totals = MacroTotals.of(<FoodEntry>[first, second]);
      expect(totals.calories, 420);
      expect(totals.protein, 34);
      expect(totals.carbs, 57);
      expect(totals.fats, 7);
      expect(totals.sodium, 82);
    });

    test('empty lists total zero', () {
      final MacroTotals totals = MacroTotals.of(const <FoodEntry>[]);
      expect(totals.calories, 0);
      expect(totals.protein, 0);
    });
  });
}
