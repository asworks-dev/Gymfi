// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'json_helpers.dart';

class FoodEntry {
  const FoodEntry({
    required this.id,
    required this.name,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
    required this.sodium,
    required this.amount,
    required this.amountType,
    required this.timestamp,
  });

  final String id;
  final String name;
  final double calories;
  final double protein;
  final double carbs;
  final double fats;
  final double sodium;
  final double amount;
  final String amountType;

  /// Milliseconds since epoch, exactly as the web app stored it.
  final int timestamp;

  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(timestamp);

  factory FoodEntry.fromDraft(FoodDraft draft, {required String id, required int timestamp}) {
    return FoodEntry(
      id: id,
      name: draft.name,
      calories: draft.calories,
      protein: draft.protein,
      carbs: draft.carbs,
      fats: draft.fats,
      sodium: draft.sodium,
      amount: draft.amount,
      amountType: draft.amountType,
      timestamp: timestamp,
    );
  }

  FoodEntry copyWith({
    String? name,
    double? calories,
    double? protein,
    double? carbs,
    double? fats,
    double? sodium,
    double? amount,
    String? amountType,
    int? timestamp,
  }) {
    return FoodEntry(
      id: id,
      name: name ?? this.name,
      calories: calories ?? this.calories,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fats: fats ?? this.fats,
      sodium: sodium ?? this.sodium,
      amount: amount ?? this.amount,
      amountType: amountType ?? this.amountType,
      timestamp: timestamp ?? this.timestamp,
    );
  }

  factory FoodEntry.fromJson(Map<String, dynamic> json) {
    return FoodEntry(
      id: jStr(json['id']),
      name: jStr(json['name']),
      calories: jNum(json['calories']),
      protein: jNum(json['protein']),
      carbs: jNum(json['carbs']),
      fats: jNum(json['fats']),
      sodium: jNum(json['sodium']),
      amount: jNum(json['amount']),
      amountType: jStr(json['amountType'], 'grams'),
      timestamp: jInt(json['timestamp']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fats': fats,
        'sodium': sodium,
        'amount': amount,
        'amountType': amountType,
        'timestamp': timestamp,
      };
}

/// The `Omit<FoodEntry, 'id' | 'timestamp'>` shape used by search, AI and recipes.
class FoodDraft {
  const FoodDraft({
    required this.name,
    required this.amount,
    required this.amountType,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
    required this.sodium,
  });

  final String name;
  final double amount;
  final String amountType;
  final double calories;
  final double protein;
  final double carbs;
  final double fats;
  final double sodium;

  factory FoodDraft.fromJson(Map<String, dynamic> json) {
    return FoodDraft(
      name: jStr(json['name'], 'Unknown'),
      amount: jNum(json['amount'], 1),
      amountType: jStr(json['amountType'], 'serving'),
      calories: jNum(json['calories']),
      protein: jNum(json['protein']),
      carbs: jNum(json['carbs']),
      fats: jNum(json['fats']),
      sodium: jNum(json['sodium']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'amount': amount,
        'amountType': amountType,
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fats': fats,
        'sodium': sodium,
      };

  FoodDraft scaled(double factor) {
    return FoodDraft(
      name: name,
      amount: amount,
      amountType: amountType,
      calories: calories * factor,
      protein: protein * factor,
      carbs: carbs * factor,
      fats: fats * factor,
      sodium: sodium * factor,
    );
  }
}

class MacroTotals {
  const MacroTotals({
    this.calories = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fats = 0,
    this.sodium = 0,
  });

  final double calories;
  final double protein;
  final double carbs;
  final double fats;
  final double sodium;

  static MacroTotals of(Iterable<FoodEntry> entries) {
    double calories = 0;
    double protein = 0;
    double carbs = 0;
    double fats = 0;
    double sodium = 0;
    for (final FoodEntry entry in entries) {
      calories += entry.calories;
      protein += entry.protein;
      carbs += entry.carbs;
      fats += entry.fats;
      sodium += entry.sodium;
    }
    return MacroTotals(
      calories: calories,
      protein: protein,
      carbs: carbs,
      fats: fats,
      sodium: sodium,
    );
  }
}
