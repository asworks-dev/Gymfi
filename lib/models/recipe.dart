// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'json_helpers.dart';

class RecipeIngredient {
  const RecipeIngredient({
    required this.id,
    required this.name,
    required this.amount,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
    required this.sodium,
    required this.amountType,
  });

  final String id;
  final String name;
  final double amount;
  final double calories;
  final double protein;
  final double carbs;
  final double fats;
  final double sodium;
  final String amountType;

  /// Scale nutrients for a new amount, always computed from the *pristine*
  /// amounts. The web app mutated its own ingredient list on every edit, which
  /// compounded the ratio; here the caller keeps the original list.
  RecipeIngredient scaledTo(double newAmount) {
    final double factor = amount <= 0 ? 1 : newAmount / amount;
    return RecipeIngredient(
      id: id,
      name: name,
      amount: newAmount,
      calories: calories * factor,
      protein: protein * factor,
      carbs: carbs * factor,
      fats: fats * factor,
      sodium: sodium * factor,
      amountType: amountType,
    );
  }

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) {
    return RecipeIngredient(
      id: jStr(json['id']),
      name: jStr(json['name']),
      amount: jNum(json['amount'], 1),
      calories: jNum(json['calories']),
      protein: jNum(json['protein']),
      carbs: jNum(json['carbs']),
      fats: jNum(json['fats']),
      sodium: jNum(json['sodium']),
      amountType: jStr(json['amountType'], 'serving'),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'amount': amount,
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fats': fats,
        'sodium': sodium,
        'amountType': amountType,
      };
}

class Recipe {
  const Recipe({
    required this.id,
    required this.name,
    required this.ingredients,
    required this.instructions,
    required this.timestamp,
  });

  final String id;
  final String name;
  final List<RecipeIngredient> ingredients;
  final String instructions;
  final int timestamp;

  double get calories => ingredients.fold(
    0,
    (double sum, RecipeIngredient i) => sum + i.calories,
  );

  double get protein => ingredients.fold(
    0,
    (double sum, RecipeIngredient i) => sum + i.protein,
  );

  double get carbs => ingredients.fold(
    0,
    (double sum, RecipeIngredient i) => sum + i.carbs,
  );

  double get fats => ingredients.fold(
    0,
    (double sum, RecipeIngredient i) => sum + i.fats,
  );

  factory Recipe.fromJson(Map<String, dynamic> json) {
    return Recipe(
      id: jStr(json['id']),
      name: jStr(json['name']),
      ingredients: jMapList(json['ingredients'])
          .map(RecipeIngredient.fromJson)
          .toList(growable: false),
      instructions: jStr(json['instructions']),
      timestamp: jInt(json['timestamp']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'ingredients': ingredients.map((RecipeIngredient i) => i.toJson()).toList(growable: false),
        'instructions': instructions,
        'timestamp': timestamp,
      };
}
