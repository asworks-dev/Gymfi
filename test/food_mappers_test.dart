// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/models/food_result.dart';
import 'package:gymfi_flutter/services/barcode_service.dart';
import 'package:gymfi_flutter/services/food_service.dart';

Map<String, dynamic> _usdaFood({
  String description = 'Egg, whole, raw, fresh',
  String? brand,
  List<Map<String, dynamic>>? measures,
}) {
  return <String, dynamic>{
    'description': description,
    'brandName': brand,
    'foodNutrients': <Map<String, dynamic>>[
      <String, dynamic>{'nutrientName': 'Energy', 'value': 143},
      <String, dynamic>{'nutrientName': 'Protein', 'value': 12.6},
      <String, dynamic>{'nutrientName': 'Carbohydrate, by difference', 'value': 0.7},
      <String, dynamic>{'nutrientName': 'Total lipid (fat)', 'value': 9.5},
      <String, dynamic>{'nutrientName': 'Sodium, Na', 'value': 142},
    ],
    'foodMeasures': measures ?? <Map<String, dynamic>>[],
  };
}

void main() {
  group('USDA mapper', () {
    test('maps nutrients and prefixed brand names', () {
      final List<FoodResult> results = FoodService.mapUsda(<String, dynamic>{
        'foods': <Map<String, dynamic>>[_usdaFood(brand: 'Happy Eggs')],
      });
      expect(results, hasLength(1));
      final FoodResult food = results.single;
      expect(food.name, 'Happy Eggs - Egg, whole, raw, fresh');
      expect(food.caloriesPer100g, 143);
      expect(food.proteinPer100g, 12.6);
      expect(food.carbsPer100g, 0.7);
      expect(food.fatsPer100g, 9.5);
      expect(food.sodiumPer100g, 142);
      expect(food.source, 'USDA');
    });

    test('always offers 100g and de-duplicates USDA measures', () {
      final List<FoodResult> results = FoodService.mapUsda(<String, dynamic>{
        'foods': <Map<String, dynamic>>[
          _usdaFood(
            description: 'Rice, white, cooked',
            measures: <Map<String, dynamic>>[
              <String, dynamic>{'disseminationText': 'cup', 'gramWeight': 243},
              <String, dynamic>{'disseminationText': 'Cup', 'gramWeight': 243},
              <String, dynamic>{'modifier': 'tbsp', 'gramWeight': 15},
            ],
          ),
        ],
      });
      final FoodResult food = results.single;
      expect(food.measures.first.label, '100g');
      expect(food.measures.map((FoodMeasure m) => m.label), <String>['100g', 'Cup', 'Tbsp']);
      expect(food.measureFor('Cup')!.gramWeight, 243);
    });

    test('adds piece fallbacks for eggs that lack them', () {
      final List<FoodResult> results = FoodService.mapUsda(<String, dynamic>{
        'foods': <Map<String, dynamic>>[_usdaFood()],
      });
      final List<String> labels =
          results.single.measures.map((FoodMeasure m) => m.label).toList();
      expect(labels, containsAll(<String>['Large Piece', 'Medium Piece', 'Small Piece']));
    });

    test('adds spoon fallbacks for honey and syrup', () {
      final List<FoodResult> results = FoodService.mapUsda(<String, dynamic>{
        'foods': <Map<String, dynamic>>[_usdaFood(description: 'Honey')],
      });
      final List<String> labels =
          results.single.measures.map((FoodMeasure m) => m.label).toList();
      expect(labels, containsAll(<String>['Tablespoon', 'Teaspoon', 'Coffee Spoon']));
    });

    test('keeps existing egg measures instead of duplicating them', () {
      final List<FoodResult> results = FoodService.mapUsda(<String, dynamic>{
        'foods': <Map<String, dynamic>>[
          _usdaFood(
            measures: <Map<String, dynamic>>[
              <String, dynamic>{'disseminationText': 'large', 'gramWeight': 50},
            ],
          ),
        ],
      });
      final List<String> labels =
          results.single.measures.map((FoodMeasure m) => m.label).toList();
      expect(labels.contains('Large Piece'), isFalse);
      expect(labels, contains('Large'));
    });

    test('uses the kcal row when USDA also reports kilojoules', () {
      final List<FoodResult> results = FoodService.mapUsda(<String, dynamic>{
        'foods': <Map<String, dynamic>>[
          <String, dynamic>{
            'description': 'Fast foods, chicken tenders',
            'foodNutrients': <Map<String, dynamic>>[
              <String, dynamic>{'nutrientName': 'Energy', 'value': 1140, 'unitName': 'kJ'},
              <String, dynamic>{'nutrientName': 'Energy', 'value': 271, 'unitName': 'KCAL'},
            ],
          },
        ],
      });
      expect(results.single.caloriesPer100g, 271);
    });

    test('converts a kJ-only energy row', () {
      final List<FoodResult> results = FoodService.mapUsda(<String, dynamic>{
        'foods': <Map<String, dynamic>>[
          <String, dynamic>{
            'description': 'Energy in kilojoules only',
            'foodNutrients': <Map<String, dynamic>>[
              <String, dynamic>{'nutrientName': 'Energy', 'value': 418.4, 'unitName': 'kJ'},
            ],
          },
        ],
      });
      expect(results.single.caloriesPer100g, closeTo(100, 0.01));
    });

    test('ignores malformed payloads', () {
      expect(FoodService.mapUsda(null), isEmpty);
      expect(FoodService.mapUsda(<String, dynamic>{}), isEmpty);
    });
  });

  group('Open Food Facts search mapper', () {
    test('converts energy kJ to kcal and sodium g to mg', () {
      final List<FoodResult> results = FoodService.mapOffSearch(<String, dynamic>{
        'products': <Map<String, dynamic>>[
          <String, dynamic>{
            'product_name': 'Protein Bar',
            'brands': 'Barebells',
            'nutriments': <String, dynamic>{
              'energy-kj_100g': 418.4,
              'proteins_100g': 20,
              'carbohydrates_100g': 10,
              'fat_100g': 8,
              'sodium_100g': 0.2,
            },
          },
        ],
      });
      final FoodResult food = results.single;
      expect(food.name, 'Barebells - Protein Bar');
      expect(food.caloriesPer100g, closeTo(100, 0.01));
      expect(food.proteinPer100g, 20);
      expect(food.sodiumPer100g, closeTo(200, 0.01));
      expect(food.source, 'Open Food Facts');
    });

    test('uses serving_quantity for the serving measure', () {
      final List<FoodResult> results = FoodService.mapOffSearch(<String, dynamic>{
        'products': <Map<String, dynamic>>[
          <String, dynamic>{
            'product_name': 'Yoghurt',
            'serving_quantity': '150',
            'serving_size': '1 cup (150 g)',
            'nutriments': <String, dynamic>{'energy-kcal_100g': 60},
          },
        ],
      });
      final FoodResult food = results.single;
      expect(food.measures.length, 2);
      expect(food.measures[1].label, 'Serving (150g)');
      expect(food.measures[1].gramWeight, 150);
    });

    test('prefers the gram weight in parentheses over a package fraction', () {
      final List<FoodResult> results = FoodService.mapOffSearch(<String, dynamic>{
        'products': <Map<String, dynamic>>[
          <String, dynamic>{
            'product_name': 'Thai Peanut Noodle Kit',
            'serving_quantity': '0.333',
            'serving_size': '0.333 package (52 g)',
            'nutriments': <String, dynamic>{'energy-kcal_100g': 385},
          },
        ],
      });
      final FoodMeasure serving = results.single.measures.last;
      expect(serving.gramWeight, 52);
      expect(serving.label, 'Serving (52g)');
    });

    test('parses a serving_size string with ounces', () {
      final List<FoodResult> results = FoodService.mapOffSearch(<String, dynamic>{
        'products': <Map<String, dynamic>>[
          <String, dynamic>{
            'product_name': 'Nuts',
            'serving_size': '1 oz',
            'nutriments': <String, dynamic>{'energy-kcal_100g': 600},
          },
        ],
      });
      expect(results.single.measures.last.gramWeight, closeTo(28.35, 0.01));
    });

    test('handles missing names and missing nutriments', () {
      final List<FoodResult> results = FoodService.mapOffSearch(<String, dynamic>{
        'products': <Map<String, dynamic>>[
          <String, dynamic>{'product_name': ''},
        ],
      });
      expect(results.single.name, 'Unknown Product');
      expect(results.single.caloriesPer100g, 0);
    });
  });

  group('Barcode mapper', () {
    test('returns null when Open Food Facts has no product', () {
      expect(BarcodeService.mapProduct(<String, dynamic>{'status': 0}), isNull);
      expect(BarcodeService.mapProduct(null), isNull);
    });

    test('maps a found product with serving measures', () {
      final FoodResult? food = BarcodeService.mapProduct(<String, dynamic>{
        'status': 1,
        'product': <String, dynamic>{
          'product_name': 'Coke Zero',
          'serving_quantity': '330',
          'nutriments': <String, dynamic>{
            'energy-kcal_100g': 0.3,
            'proteins_100g': 0,
            'carbohydrates_100g': 0,
            'fat_100g': 0,
            'sodium_100g': 0.01,
          },
        },
      });
      expect(food, isNotNull);
      expect(food!.name, 'Coke Zero');
      expect(food.measures.first.label, '100g');
      expect(food.measures.last.gramWeight, 330);
      expect(food.sodiumPer100g, closeTo(10, 0.001));
    });
  });

  group('Open Food Facts Search-a-licious mapper', () {
    test('maps hits, list brands and serving data', () {
      final List<FoodResult> results = FoodService.mapOffHits(<String, dynamic>{
        'hits': <Map<String, dynamic>>[
          <String, dynamic>{
            'code': '0233841036611',
            'brands': <String>['xx:kirkland'],
            'product_name': 'Boneless & Skinless Chicken Breasts',
            'serving_quantity': 112,
            'serving_size': '4 ounces (112 grams)',
            'nutriments': <String, dynamic>{
              'energy-kcal_100g': 98.2,
              'proteins_100g': 21.4,
              'carbohydrates_100g': 0,
              'fat_100g': 0.893,
              'sodium_100g': 0.067,
            },
          },
        ],
      });
      final FoodResult food = results.single;
      expect(food.name, 'Kirkland - Boneless & Skinless Chicken Breasts');
      expect(food.caloriesPer100g, closeTo(98.2, 0.001));
      expect(food.sodiumPer100g, closeTo(67, 0.001));
      expect(food.measures.last.gramWeight, 112);
      expect(food.source, 'Open Food Facts');
    });

    test('ignores malformed hits', () {
      expect(FoodService.mapOffHits(null), isEmpty);
      expect(FoodService.mapOffHits(<String, dynamic>{}), isEmpty);
    });
  });

  group('Spoonacular mapper', () {
    test('converts per-serving nutrition to per 100 g', () {
      final FoodResult? food = FoodService.mapSpoonProduct(<String, dynamic>{
        'title': 'Yoplait Greek Yogurt',
        'servings': <String, dynamic>{
          'number': 1,
          'size': 1,
          'unit': 'container',
          'raw': '1 container (150 g) (150 g)',
        },
        'nutrition': <String, dynamic>{
          'nutrients': <Map<String, dynamic>>[
            <String, dynamic>{'name': 'Calories', 'amount': 67, 'unit': 'kcal'},
            <String, dynamic>{'name': 'Protein', 'amount': 10, 'unit': 'g'},
            <String, dynamic>{'name': 'Carbohydrates', 'amount': 6.67, 'unit': 'g'},
            <String, dynamic>{'name': 'Fat', 'amount': 0, 'unit': 'g'},
            <String, dynamic>{'name': 'Sodium', 'amount': 125, 'unit': 'mg'},
          ],
        },
      });
      expect(food, isNotNull);
      expect(food!.caloriesPer100g, closeTo(44.67, 0.01));
      expect(food.proteinPer100g, closeTo(6.67, 0.01));
      expect(food.carbsPer100g, closeTo(4.45, 0.01));
      expect(food.sodiumPer100g, closeTo(83.33, 0.01));
      expect(food.measures.last.gramWeight, 150);
      expect(food.source, 'Spoonacular');
    });

    test('uses the serving size when the unit is grams', () {
      final FoodResult? food = FoodService.mapSpoonProduct(<String, dynamic>{
        'title': 'Noodle Kit',
        'servings': <String, dynamic>{'number': 3, 'size': 52, 'unit': 'g'},
        'nutrition': <String, dynamic>{
          'nutrients': <Map<String, dynamic>>[
            <String, dynamic>{'name': 'Calories', 'amount': 200, 'unit': 'kcal'},
          ],
        },
      });
      expect(food!.caloriesPer100g, closeTo(384.62, 0.01));
      expect(food.measures.last.gramWeight, 52);
    });

    test('skips products without a title and tolerates missing nutrition', () {
      expect(FoodService.mapSpoonProduct(<String, dynamic>{'title': ''}), isNull);
      final FoodResult? food = FoodService.mapSpoonProduct(<String, dynamic>{
        'title': 'Mystery',
        'nutrition': <String, dynamic>{},
      });
      expect(food!.caloriesPer100g, 0);
    });
  });

  group('USDA barcode matcher', () {
    test('requires an exact gtinUpc match, including leading zeros', () {
      final Map<String, dynamic> payload = <String, dynamic>{
        'foods': <Map<String, dynamic>>[
          <String, dynamic>{'description': 'Other', 'gtinUpc': '111', 'foodNutrients': <dynamic>[]},
          <String, dynamic>{
            'description': 'Thai Peanut Noodle Kit',
            'gtinUpc': '0737628064502',
            'foodNutrients': <dynamic>[],
          },
        ],
      };
      expect(FoodService.mapUsdaBarcode(payload, '737628064502')!.name, 'Thai Peanut Noodle Kit');
      expect(FoodService.mapUsdaBarcode(payload, '999'), isNull);
    });
  });
}
