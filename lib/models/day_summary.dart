// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'food_entry.dart';
import 'json_helpers.dart';

/// One food line in a closed day. The line is frozen at close time, so a later
/// edit to the diary cannot rewrite history.
class DaySummaryMeal {
  const DaySummaryMeal({
    required this.name,
    required this.amount,
    required this.amountType,
    required this.calories,
    required this.protein,
  });

  final String name;
  final double amount;
  final String amountType;
  final double calories;
  final double protein;

  factory DaySummaryMeal.fromEntry(FoodEntry entry) => DaySummaryMeal(
    name: entry.name,
    amount: entry.amount,
    amountType: entry.amountType,
    calories: entry.calories,
    protein: entry.protein,
  );

  factory DaySummaryMeal.fromJson(Map<String, dynamic> json) => DaySummaryMeal(
    name: jStr(json['name']),
    amount: jNum(json['amount']),
    amountType: jStr(json['amountType'], 'grams'),
    calories: jNum(json['calories']),
    protein: jNum(json['protein']),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'name': name,
    'amount': amount,
    'amountType': amountType,
    'calories': calories,
    'protein': protein,
  };
}

/// The app-written record for one closed day. It is built from the local diary
/// only and never from an AI call.
class DaySummary {
  const DaySummary({
    required this.date,
    required this.calories,
    required this.protein,
    required this.meals,
    required this.closedAt,
  });

  /// `yyyy-MM-dd` in local time.
  final String date;
  final double calories;
  final double protein;
  final List<DaySummaryMeal> meals;

  /// Milliseconds since epoch.
  final int closedAt;

  bool get isEmpty => meals.isEmpty;

  factory DaySummary.fromEntries(
    String date,
    List<FoodEntry> entries, {
    required int closedAt,
  }) {
    double calories = 0;
    double protein = 0;
    for (final FoodEntry entry in entries) {
      calories += entry.calories;
      protein += entry.protein;
    }
    return DaySummary(
      date: date,
      calories: calories,
      protein: protein,
      meals: <DaySummaryMeal>[
        for (final FoodEntry entry in entries) DaySummaryMeal.fromEntry(entry),
      ],
      closedAt: closedAt,
    );
  }

  factory DaySummary.fromJson(Map<String, dynamic> json) => DaySummary(
    date: jStr(json['date']),
    calories: jNum(json['calories']),
    protein: jNum(json['protein']),
    meals: jMapList(json['meals']).map(DaySummaryMeal.fromJson).toList(
      growable: false,
    ),
    closedAt: jInt(json['closedAt']),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'date': date,
    'calories': calories,
    'protein': protein,
    'meals': meals.map((DaySummaryMeal meal) => meal.toJson()).toList(
      growable: false,
    ),
    'closedAt': closedAt,
  };
}
