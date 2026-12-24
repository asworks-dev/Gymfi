// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/config/keys.dart';
import 'package:gymfi_flutter/services/barcode_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object value, [int status = 200]) =>
    http.Response(jsonEncode(value), status);

void main() {
  setUp(() => AppKeys.applyFoodKeys(usda: 'test', spoonacular: 'test'));
  tearDown(() => AppKeys.applyFoodKeys(usda: '', spoonacular: ''));

  test('prefers Open Food Facts when it has the product', () async {
    final List<String> hosts = <String>[];
    final BarcodeService service = BarcodeService(
      client: MockClient((http.Request request) async {
        hosts.add(request.url.host);
        return _json(<String, dynamic>{
          'status': 1,
          'product': <String, dynamic>{
            'product_name': 'Coke Zero',
            'nutriments': <String, dynamic>{'energy-kcal_100g': 0.3},
          },
        });
      }),
    );

    final BarcodeLookup? lookup = await service.lookup('5449000000996');

    expect(lookup, isNotNull);
    expect(lookup!.source, 'Open Food Facts');
    expect(lookup.food.name, 'Coke Zero');
    expect(hosts, <String>['world.openfoodfacts.org']);
  });

  test('falls through Open Food Facts to USDA', () async {
    final List<String> hosts = <String>[];
    final BarcodeService service = BarcodeService(
      client: MockClient((http.Request request) async {
        hosts.add(request.url.host);
        if (request.url.host == 'world.openfoodfacts.org') {
          return _json(<String, dynamic>{'status': 0});
        }
        return _json(<String, dynamic>{
          'foods': <Map<String, dynamic>>[
            <String, dynamic>{
              'description': 'Thai Peanut Noodle Kit',
              'gtinUpc': '737628064502',
              'foodNutrients': <Map<String, dynamic>>[
                <String, dynamic>{'nutrientName': 'Energy', 'value': 200},
                <String, dynamic>{'nutrientName': 'Protein', 'value': 5},
              ],
            },
          ],
        });
      }),
    );

    final BarcodeLookup? lookup = await service.lookup('737628064502');

    expect(lookup, isNotNull);
    expect(lookup!.source, 'USDA');
    expect(lookup.food.name, 'Thai Peanut Noodle Kit');
    expect(lookup.food.caloriesPer100g, 200);
    expect(hosts, <String>['world.openfoodfacts.org', 'api.nal.usda.gov']);
  });

  test('uses Spoonacular only after Open Food Facts and USDA miss', () async {
    final List<String> hosts = <String>[];
    final BarcodeService service = BarcodeService(
      client: MockClient((http.Request request) async {
        hosts.add(request.url.host);
        if (request.url.host == 'world.openfoodfacts.org') {
          return _json(<String, dynamic>{'status': 0});
        }
        if (request.url.host == 'api.nal.usda.gov') {
          return _json(<String, dynamic>{'foods': <dynamic>[]});
        }
        return _json(<String, dynamic>{
          'title': 'Thai Kitchen Peanut Noodle Kit',
          'servings': <String, dynamic>{'size': 52, 'unit': 'g'},
          'nutrition': <String, dynamic>{
            'nutrients': <Map<String, dynamic>>[
              <String, dynamic>{'name': 'Calories', 'amount': 200, 'unit': 'kcal'},
              <String, dynamic>{'name': 'Protein', 'amount': 5, 'unit': 'g'},
            ],
          },
        });
      }),
    );

    final BarcodeLookup? lookup = await service.lookup('737628064502');

    expect(lookup, isNotNull);
    expect(lookup!.source, 'Spoonacular');
    expect(lookup.food.name, 'Thai Kitchen Peanut Noodle Kit');
    expect(hosts, <String>[
      'world.openfoodfacts.org',
      'api.nal.usda.gov',
      'api.spoonacular.com',
    ]);
  });

  test('returns null when every database misses', () async {
    final BarcodeService service = BarcodeService(
      client: MockClient((http.Request request) async {
        if (request.url.host == 'world.openfoodfacts.org') {
          return _json(<String, dynamic>{'status': 0});
        }
        if (request.url.host == 'api.nal.usda.gov') {
          return _json(<String, dynamic>{'foods': <dynamic>[]});
        }
        return _json(<String, dynamic>{}, 404);
      }),
    );

    expect(await service.lookup('0000000000000'), isNull);
  });

  test('the scanner can show which database is being checked', () async {
    final List<String> steps = <String>[];
    final BarcodeService service = BarcodeService(
      client: MockClient((http.Request request) async {
        if (request.url.host == 'world.openfoodfacts.org') {
          return _json(<String, dynamic>{'status': 0});
        }
        if (request.url.host == 'api.nal.usda.gov') {
          return _json(<String, dynamic>{'foods': <dynamic>[]});
        }
        return _json(<String, dynamic>{}, 404);
      }),
    );

    await service.lookup('0000000000000', onProgress: steps.add);

    expect(steps, <String>[
      'Checking Open Food Facts…',
      'Checking USDA…',
      'Checking Spoonacular…',
    ]);
  });

  test('a network failure in one database still lets the next answer', () async {
    final BarcodeService service = BarcodeService(
      client: MockClient((http.Request request) async {
        if (request.url.host == 'world.openfoodfacts.org') {
          throw const SocketExceptionStub();
        }
        return _json(<String, dynamic>{
          'foods': <Map<String, dynamic>>[
            <String, dynamic>{
              'description': 'Fallback Food',
              'gtinUpc': '12345678',
              'foodNutrients': <dynamic>[],
            },
          ],
        });
      }),
    );

    final BarcodeLookup? lookup = await service.lookup('12345678');
    expect(lookup!.source, 'USDA');
    expect(lookup.food.name, 'Fallback Food');
  });
}

class SocketExceptionStub implements Exception {
  const SocketExceptionStub();
}
