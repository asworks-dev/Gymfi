// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/models/food_result.dart';
import 'package:gymfi_flutter/services/food_service.dart';
import 'package:gymfi_flutter/sheets/search_sheet.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

FoodResult _food(String name, String source) => FoodResult(
  name: name,
  caloriesPer100g: 52,
  proteinPer100g: 0.3,
  carbsPer100g: 14,
  fatsPer100g: 0.2,
  sodiumPer100g: 1,
  measures: const <FoodMeasure>[FoodMeasure(label: '100g', gramWeight: 100)],
  source: source,
);

class _ControlledFoodService extends FoodService {
  final StreamController<FoodSearchReport> controller =
      StreamController<FoodSearchReport>();

  @override
  Stream<FoodSearchReport> searchStream(String query) => controller.stream;

  @override
  Future<FoodSearchReport> searchAll(String query) async =>
      const FoodSearchReport(
        results: <FoodResult>[],
        counts: <String, int>{},
        failed: <String>[],
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('rows show before the slowest source, with a pending label', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    final _ControlledFoodService food = _ControlledFoodService();
    addTearDown(food.controller.close);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: Scaffold(
            body: SearchSheet(initialQuery: 'apple', foodService: food),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    food.controller.add(
      FoodSearchReport(
        results: <FoodResult>[_food('Apple', 'USDA')],
        counts: const <String, int>{'USDA': 1},
        failed: const <String>[],
        pending: const <String>['Spoonacular'],
        timings: const <String, int>{'USDA': 5},
      ),
    );
    await tester.pump();

    expect(find.text('APPLE'), findsOneWidget);
    expect(find.text('USDA 1'), findsOneWidget);
    expect(find.text('SPOONACULAR SEARCHING'), findsOneWidget);
    expect(find.text('MORE SOURCES ARE STILL SEARCHING…'), findsOneWidget);

    food.controller.add(
      FoodSearchReport(
        results: <FoodResult>[
          _food('Apple', 'USDA'),
          _food('Apple juice', 'Spoonacular'),
        ],
        counts: const <String, int>{'USDA': 1, 'Spoonacular': 1},
        failed: const <String>[],
        timings: const <String, int>{'USDA': 5, 'Spoonacular': 120},
      ),
    );
    await tester.pump();

    expect(find.text('APPLE'), findsOneWidget);
    expect(find.text('APPLE JUICE'), findsOneWidget);
    expect(find.text('SPOONACULAR SEARCHING'), findsNothing);
    expect(find.text('MORE SOURCES ARE STILL SEARCHING…'), findsNothing);
  });
}
