// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/models/custom_food.dart';
import 'package:gymfi_flutter/models/food_result.dart';
import 'package:gymfi_flutter/services/food_service.dart';
import 'package:gymfi_flutter/services/key_vault.dart';
import 'package:gymfi_flutter/sheets/search_sheet.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

FoodResult _rice() => const FoodResult(
  name: 'Rice',
  caloriesPer100g: 130,
  proteinPer100g: 2.7,
  carbsPer100g: 28,
  fatsPer100g: 0.3,
  sodiumPer100g: 1,
  measures: <FoodMeasure>[FoodMeasure(label: '100 g', gramWeight: 100)],
  source: 'USDA',
);

class _RiceFoodService extends FoodService {
  @override
  Stream<FoodSearchReport> searchStream(String query) async* {
    yield FoodSearchReport(
      results: <FoodResult>[_rice()],
      counts: const <String, int>{'USDA': 1},
      failed: const <String>[],
    );
  }
}

FoodResult _egg() => const FoodResult(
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
    FoodMeasure(label: 'Small Piece', gramWeight: 38),
  ],
  source: 'USDA',
);

FoodResult _honey() => const FoodResult(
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
    FoodMeasure(label: 'Coffee Spoon', gramWeight: 5),
    FoodMeasure(label: 'Cup', gramWeight: 340),
  ],
  source: 'USDA',
);

class _EggFoodService extends FoodService {
  @override
  Stream<FoodSearchReport> searchStream(String query) async* {
    yield FoodSearchReport(
      results: <FoodResult>[_egg()],
      counts: const <String, int>{'USDA': 1},
      failed: const <String>[],
    );
  }
}

class _HoneyFoodService extends FoodService {
  @override
  Stream<FoodSearchReport> searchStream(String query) async* {
    yield FoodSearchReport(
      results: <FoodResult>[_honey()],
      counts: const <String, int>{'USDA': 1},
      failed: const <String>[],
    );
  }
}

class _SilentFoodService extends FoodService {
  @override
  Stream<FoodSearchReport> searchStream(String query) async* {
    yield const FoodSearchReport(
      results: <FoodResult>[],
      counts: <String, int>{},
      failed: <String>[],
    );
  }
}

CustomFood _food(String id, String name) => CustomFood(
  id: id,
  name: name,
  calories: 120,
  protein: 10,
  carbs: 20,
  fats: 3,
  sodium: 1,
  servingSizeGrams: 100,
);

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppState state = await AppState.bootstrap(vault: MemoryKeyVault());
  state.saveSettings(
    state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
  );
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a typed search opens the row and logs 70 g', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: Scaffold(
            body: SearchSheet(
              initialQuery: 'ric',
              foodService: _RiceFoodService(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();

    expect(find.byKey(const ValueKey<String>('food-row-Rice')), findsOneWidget);
    expect(find.text('130 KCAL · 3 G PROTEIN'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('food-row-Rice')));
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('food-detail-grams')),
      findsOneWidget,
    );

    await tester.tap(find.text('GRAMS'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, '70');
    await tester.pump();
    expect(find.text('= 70 g'), findsOneWidget);

    final Finder submit = find.byKey(const ValueKey<String>('food-log-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump(const Duration(milliseconds: 300));

    expect(state.logs, hasLength(1));
    expect(state.logs.single.name, 'Rice');
    expect(state.logs.single.amount, 70);
    expect(state.logs.single.amountType, 'grams');
  });

  testWidgets('the local filter ignores accents and has no lock row', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    state.addCustomFood(_food('v1', 'Poulet Rôti'));
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: Scaffold(
            body: SearchSheet(
              initialQuery: 'roti',
              foodService: _SilentFoodService(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('POULET RÔTI'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
    expect(find.textContaining('YOUR VAULT · 100 G'), findsOneWidget);
  });

  testWidgets('the unified row fits 320 px', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: Scaffold(
            body: SearchSheet(
              initialQuery: 'ric',
              foodService: _RiceFoodService(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey<String>('food-row-Rice')), findsOneWidget);
    expect(find.text('130 KCAL · 3 G PROTEIN'), findsOneWidget);
  });

  testWidgets('an egg row shows one large piece, not 100 g', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: Scaffold(
            body: SearchSheet(
              initialQuery: 'egg',
              foodService: _EggFoodService(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();

    expect(find.text('78 KCAL · 7 G PROTEIN'), findsOneWidget);
    expect(find.text('USDA · 1 LARGE PIECE (50 G)'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('food-row-Whole egg')));
    await tester.pump();
    expect(find.text('= 50 g'), findsOneWidget);

    await tester.ensureVisible(find.text('MEDIUM PIECE'));
    await tester.tap(find.text('MEDIUM PIECE'));
    await tester.pump();
    expect(find.text('= 44 g'), findsOneWidget);
    expect(find.text('68'), findsOneWidget);

    await tester.ensureVisible(find.text('SMALL PIECE'));
    await tester.tap(find.text('SMALL PIECE'));
    await tester.pump();
    expect(find.text('= 38 g'), findsOneWidget);
    expect(find.text('59'), findsOneWidget);

    await tester.ensureVisible(find.text('100G'));
    await tester.tap(find.text('100G'));
    await tester.pump();
    expect(find.text('= 100 g'), findsOneWidget);
    expect(find.text('155'), findsOneWidget);
  });

  testWidgets('spoon chips each show their own macros and log them', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: Scaffold(
            body: SearchSheet(
              initialQuery: 'honey',
              foodService: _HoneyFoodService(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();

    expect(find.text('64 KCAL · 0 G PROTEIN'), findsOneWidget);
    expect(find.text('USDA · 1 TABLESPOON (21 G)'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('food-row-Honey')));
    await tester.pump();
    expect(find.text('= 21 g'), findsOneWidget);

    await tester.ensureVisible(find.text('TEASPOON'));
    await tester.tap(find.text('TEASPOON'));
    await tester.pump();
    expect(find.text('= 7 g'), findsOneWidget);
    expect(find.text('21'), findsOneWidget);

    await tester.ensureVisible(find.text('COFFEE SPOON'));
    await tester.tap(find.text('COFFEE SPOON'));
    await tester.pump();
    expect(find.text('= 5 g'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);

    await tester.ensureVisible(find.text('CUP'));
    await tester.tap(find.text('CUP'));
    await tester.pump();
    expect(find.text('= 340 g'), findsOneWidget);
    expect(find.text('1034'), findsOneWidget);

    // Typed grams keep working, and a chip still switches away from them.
    await tester.tap(find.text('GRAMS'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, '100');
    await tester.pump();
    expect(find.text('304'), findsOneWidget);

    await tester.ensureVisible(find.text('TEASPOON'));
    await tester.tap(find.text('TEASPOON'));
    await tester.pump();
    expect(find.text('= 7 g'), findsOneWidget);

    final Finder submit = find.byKey(const ValueKey<String>('food-log-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump(const Duration(milliseconds: 300));

    expect(state.logs, hasLength(1));
    expect(state.logs.single.amountType, 'Teaspoon');
    expect(state.logs.single.amount, 1);
    expect(state.logs.single.calories, closeTo(21.28, 0.01));
  });
}
