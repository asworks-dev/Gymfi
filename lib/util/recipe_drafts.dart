// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import '../models/food_entry.dart';
import '../models/recipe.dart';

/// Converts every ingredient of [recipe] into a log draft, scaling from the
/// pristine ingredient with the user's edited amount (falling back to the
/// saved amount). The web app looped over a stale state closure here, so only
/// the last ingredient was ever saved; this returns the full batch.
List<FoodDraft> buildRecipeDrafts(Recipe recipe, Map<int, String> amounts) {
  final List<FoodDraft> drafts = <FoodDraft>[];
  for (int index = 0; index < recipe.ingredients.length; index++) {
    final RecipeIngredient ingredient = recipe.ingredients[index];
    final double amount =
        double.tryParse(amounts[index]?.trim() ?? '') ?? ingredient.amount;
    final RecipeIngredient scaled = ingredient.scaledTo(amount);
    drafts.add(
      FoodDraft(
        name: scaled.name,
        amount: scaled.amount,
        amountType: scaled.amountType,
        calories: scaled.calories,
        protein: scaled.protein,
        carbs: scaled.carbs,
        fats: scaled.fats,
        sodium: scaled.sodium,
      ),
    );
  }
  return drafts;
}
