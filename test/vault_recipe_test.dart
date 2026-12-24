// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/models/custom_food.dart';
import 'package:gymfi_flutter/models/recipe.dart';
import 'package:gymfi_flutter/services/key_vault.dart';
import 'package:gymfi_flutter/sheets/custom_db_sheet.dart';
import 'package:gymfi_flutter/sheets/recipes_sheet.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppState state = await AppState.bootstrap(vault: MemoryKeyVault());
  state.saveSettings(
    state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
  );
  return state;
}

CustomFood _food({double protein = 3}) => CustomFood(
  id: 'v1',
  name: 'Cooked white rice',
  calories: 130,
  protein: protein,
  carbs: 28,
  fats: 0.3,
  sodium: 1,
  servingSizeGrams: 100,
);

Recipe _recipe() => const Recipe(
  id: 'r1',
  name: 'Rice bowl',
  ingredients: <RecipeIngredient>[
    RecipeIngredient(
      id: 'i1',
      name: 'Rice',
      amount: 100,
      calories: 130,
      protein: 3,
      carbs: 28,
      fats: 0.3,
      sodium: 1,
      amountType: 'grams',
    ),
  ],
  instructions: 'Cook the rice.',
  timestamp: 1,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a vault food opens, edits protein and survives a restart', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    state.addCustomFood(_food());
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: const Scaffold(body: CustomDbSheet()),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('130 KCAL · 3 G PROTEIN'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('vault-row-v1')));
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('vault-protein')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey<String>('vault-protein')),
      '9.5',
    );
    await tester.pump();
    final Finder save = find.byKey(const ValueKey<String>('vault-save'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();

    expect(state.customFoods.single.protein, 9.5);
    expect(state.customFoods.single.name, 'Cooked white rice');
    await tester.pump(const Duration(milliseconds: 300));
    await state.persistNow();

    final AppState reloaded = await AppState.bootstrap(
      vault: MemoryKeyVault(),
    );
    expect(reloaded.customFoods.single.protein, 9.5);
    expect(reloaded.customFoods.single.calories, 130);
  });

  testWidgets('a recipe opens, edits an amount and logs the new amount', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    state.addRecipe(_recipe());
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: const Scaffold(body: RecipesSheet()),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('130 KCAL · 3 G PROTEIN'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('recipe-row-r1')));
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('recipe-edit')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('recipe-edit')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('recipe-amount-0')));
    await tester.pump();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('recipe-amount-field')),
        matching: find.byType(TextField),
      ),
      '200',
    );
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey<String>('recipe-amount-save')),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('200'), findsWidgets);

    final Finder save = find.byKey(const ValueKey<String>('recipe-save'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    expect(state.recipes.single.ingredients.single.amount, 200);
    expect(state.recipes.single.ingredients.single.calories, 260);

    final Finder log = find.byKey(const ValueKey<String>('recipe-log'));
    await tester.ensureVisible(log);
    await tester.tap(log);
    await tester.pump();
    final Finder logNow = find.byKey(
      const ValueKey<String>('recipe-log-now'),
    );
    await tester.ensureVisible(logNow);
    await tester.tap(logNow);
    await tester.pump(const Duration(milliseconds: 300));

    expect(state.logs.single.name, 'Rice');
    expect(state.logs.single.amount, 200);
    expect(state.logs.single.calories, 260);
  });
}
