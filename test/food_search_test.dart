// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/config/keys.dart';
import 'package:gymfi_flutter/models/food_result.dart';
import 'package:gymfi_flutter/services/food_service.dart';
import 'package:http/http.dart' as http;

FoodResult _food(String name, {String? source, double calories = 50}) =>
    FoodResult(
      name: name,
      caloriesPer100g: calories,
      proteinPer100g: 1,
      carbsPer100g: 10,
      fatsPer100g: 1,
      sodiumPer100g: 1,
      measures: const <FoodMeasure>[
        FoodMeasure(label: '100g', gramWeight: 100),
      ],
      source: source,
    );

/// Answers each database after a set delay and records how often it was asked.
class _TimedClient extends http.BaseClient {
  _TimedClient(
    this.delays, {
    this.usdaName = 'Apple',
    this.offName = 'Apple',
    this.spoonName = 'Apple juice',
    this.failNext = 0,
    this.gates = const <String, Completer<void>>{},
  });

  final Map<String, Duration> delays;

  /// Hosts whose answer waits for a test-held gate instead of a timer.
  final Map<String, Completer<void>> gates;
  final String usdaName;
  final String offName;
  final String spoonName;
  int failNext;
  final Map<String, int> calls = <String, int>{};

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final String host = request.url.host;
    calls[host] = (calls[host] ?? 0) + 1;
    final Completer<void>? gate = gates[host];
    if (gate != null) {
      await gate.future;
    } else {
      await Future<void>.delayed(delays[host] ?? const Duration(milliseconds: 1));
    }
    if (failNext > 0) {
      failNext--;
      return http.StreamedResponse(
        Stream<List<int>>.value(utf8.encode('{}')),
        503,
        headers: <String, String>{'content-type': 'application/json'},
      );
    }
    final String body;
    if (host.contains('nal.usda.gov')) {
      body = jsonEncode(<String, dynamic>{
        'foods': <Map<String, dynamic>>[
          <String, dynamic>{
            'description': usdaName,
            'foodNutrients': <Map<String, dynamic>>[
              <String, dynamic>{
                'nutrientName': 'Energy',
                'value': 52,
                'unitName': 'KCAL',
              },
              <String, dynamic>{
                'nutrientName': 'Protein',
                'value': 0.3,
                'unitName': 'G',
              },
            ],
          },
        ],
      });
    } else if (host.contains('spoonacular.com')) {
      body = jsonEncode(<String, dynamic>{
        'products': <Map<String, dynamic>>[
          <String, dynamic>{
            'title': spoonName,
            'nutrition': <String, dynamic>{
              'nutrients': <Map<String, dynamic>>[
                <String, dynamic>{
                  'name': 'Calories',
                  'amount': 46,
                  'unit': 'kcal',
                },
                <String, dynamic>{
                  'name': 'Protein',
                  'amount': 0.1,
                  'unit': 'g',
                },
              ],
            },
          },
        ],
      });
    } else {
      body = jsonEncode(<String, dynamic>{
        'hits': <Map<String, dynamic>>[
          <String, dynamic>{
            'product_name': offName,
            'brands': <String>['xx:fresh'],
            'nutriments': <String, dynamic>{
              'energy-kcal_100g': 52,
              'proteins_100g': 0.3,
              'carbohydrates_100g': 14,
              'fat_100g': 0.2,
            },
          },
        ],
      });
    }
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(body)),
      200,
      headers: <String, String>{'content-type': 'application/json'},
    );
  }
}

void main() {
  setUp(() {
    FoodService.clearCache();
    AppKeys.applyFoodKeys(usda: 'test-usda', spoonacular: 'test-spoon');
  });

  tearDown(() {
    FoodService.clearCache();
    AppKeys.applyFoodKeys(usda: '', spoonacular: '');
  });

  test('a slow source does not hold back the first rows', () async {
    // Slow sources stay open until the test releases them, so this never
    // depends on machine timer speed.
    final Completer<void> offGate = Completer<void>();
    final Completer<void> spoonGate = Completer<void>();
    final _TimedClient client = _TimedClient(
      const <String, Duration>{},
      gates: <String, Completer<void>>{
        'search.openfoodfacts.org': offGate,
        'api.spoonacular.com': spoonGate,
      },
    );
    final FoodService service = FoodService(client: client);
    final List<FoodSearchReport> events = <FoodSearchReport>[];

    await for (final FoodSearchReport report in service.searchStream('apple')) {
      events.add(report);
      if (events.length == 1) {
        // The first rows are here while both slower sources are still open.
        offGate.complete();
      } else if (events.length == 2) {
        spoonGate.complete();
      }
    }

    expect(events.length, 3);
    expect(events.first.results, isNotEmpty);
    expect(events.first.results.first.name, 'Apple');
    expect(
      events.first.pending,
      containsAll(<String>['Open Food Facts', 'Spoonacular']),
    );
    expect(events[1].pending, <String>['Spoonacular']);
    expect(events.last.isComplete, isTrue);
    expect(events.last.pending, isEmpty);
    expect(
      events.last.timings.keys,
      containsAll(<String>['USDA', 'Spoonacular']),
    );
    expect(
      events.last.results.map((FoodResult food) => food.name),
      containsAll(<String>['Apple', 'Apple juice']),
    );
    // The same apple (52 kcal) from USDA and Open Food Facts is one row.
    expect(
      events.last.results
          .where((FoodResult food) => food.name == 'Apple')
          .length,
      1,
    );
  });

  test(
    'one close match from each source is interleaved by relevance',
    () async {
      final _TimedClient client = _TimedClient(
        <String, Duration>{
          'search.openfoodfacts.org': const Duration(milliseconds: 100),
          'nal.usda.gov': const Duration(milliseconds: 150),
          'api.spoonacular.com': const Duration(milliseconds: 200),
        },
        usdaName: 'Apple',
        offName: 'Pineapple',
        spoonName: 'Apple pie',
      );
      final FoodService service = FoodService(client: client);
      FoodSearchReport? last;
      await for (final FoodSearchReport report in service.searchStream(
        'apple',
      )) {
        last = report;
      }

      expect(last, isNotNull);
      expect(
        last!.results.map((FoodResult food) => food.name).toList(),
        <String>['Apple', 'Apple pie', 'Fresh - Pineapple'],
      );
      expect(last.counts, <String, int>{
        'Open Food Facts': 1,
        'USDA': 1,
        'Spoonacular': 1,
      });
    },
  );

  test('a slow source times out and is reported as failed', () async {
    final _TimedClient client = _TimedClient(<String, Duration>{
      'nal.usda.gov': const Duration(milliseconds: 5),
      'search.openfoodfacts.org': const Duration(milliseconds: 5),
      'api.spoonacular.com': const Duration(milliseconds: 300),
    });
    final FoodService service = FoodService(
      client: client,
      sourceTimeout: const Duration(milliseconds: 40),
    );

    final FoodSearchReport report = await service.searchAll('apple');

    expect(report.isComplete, isTrue);
    expect(report.pending, isEmpty);
    expect(report.failed, contains('Spoonacular'));
    expect(report.results, isNotEmpty);
  });

  test('a failed search is not cached, so a retry asks again', () async {
    final _TimedClient client = _TimedClient(<String, Duration>{
      'nal.usda.gov': const Duration(milliseconds: 2),
      'search.openfoodfacts.org': const Duration(milliseconds: 2),
      'api.spoonacular.com': const Duration(milliseconds: 2),
    }, failNext: 4);
    final FoodService service = FoodService(client: client);

    final FoodSearchReport first = await service.searchAll('apple');
    expect(first.results, isEmpty);
    expect(first.failed, isNotEmpty);

    final FoodSearchReport second = await service.searchAll('apple');
    expect(second.results, isNotEmpty);
    expect(client.calls.values.fold<int>(0, (int sum, int n) => sum + n), 8);
  });

  test('a complete repeated search uses the cache', () async {
    final _TimedClient client = _TimedClient(<String, Duration>{
      'nal.usda.gov': const Duration(milliseconds: 2),
      'search.openfoodfacts.org': const Duration(milliseconds: 2),
      'api.spoonacular.com': const Duration(milliseconds: 2),
    });
    final FoodService service = FoodService(client: client);

    await service.searchAll('apple');
    final int firstCount = client.calls.values.fold<int>(
      0,
      (int sum, int n) => sum + n,
    );
    final FoodSearchReport second = await service.searchAll('apple');
    final int secondCount = client.calls.values.fold<int>(
      0,
      (int sum, int n) => sum + n,
    );

    // Open Food Facts tries both of its endpoints at once.
    expect(firstCount, 4);
    expect(secondCount, firstCount);
    expect(second.results, isNotEmpty);
  });

  test('ranking follows the query, not the source order', () {
    final List<FoodResult> ranked = FoodService.rankResults(
      'apple',
      <FoodResult>[
        _food('Pineapple', source: 'USDA'),
        _food('Green apple', source: 'Open Food Facts'),
        _food('Apple pie', source: 'Spoonacular'),
        _food('Apple', source: 'Spoonacular'),
      ],
    );

    expect(ranked.map((FoodResult food) => food.name), <String>[
      'Apple',
      'Apple pie',
      'Green apple',
      'Pineapple',
    ]);
  });

  test('an exact multi-word match comes before a partial one', () {
    final List<FoodResult> ranked = FoodService.rankResults(
      'greek yogurt',
      <FoodResult>[
        _food('Yogurt', source: 'USDA'),
        _food('Greek yogurt, plain', source: 'Spoonacular'),
        _food('Greek yogurt', source: 'Open Food Facts'),
      ],
    );

    expect(ranked.first.name, 'Greek yogurt');
    expect(ranked[1].name, 'Greek yogurt, plain');
    expect(ranked.last.name, 'Yogurt');
  });

  test('a misspelling still finds a near name', () {
    expect(
      FoodService.relevanceScore('chikn', 'Chicken breast'),
      greaterThan(0),
    );
    expect(FoodService.relevanceScore('apple', 'Chicken breast'), 0);
  });
}
