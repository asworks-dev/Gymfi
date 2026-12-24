// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'json_helpers.dart';

class CustomFood {
  const CustomFood({
    required this.id,
    required this.name,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
    required this.sodium,
    required this.servingSizeGrams,
    this.servingUnitName,
  });

  final String id;
  final String name;
  final double calories;
  final double protein;
  final double carbs;
  final double fats;
  final double sodium;

  /// Size of one serving in grams.
  final double servingSizeGrams;
  final String? servingUnitName;

  String get unitName {
    final String unit = (servingUnitName ?? '').trim();
    return unit.isEmpty ? 'Serving' : unit;
  }

  /// Per-100 g conversion used by the search sheet, matching the web app.
  double per100(double value) {
    final double size = servingSizeGrams <= 0 ? 100 : servingSizeGrams;
    return (value / size) * 100;
  }

  factory CustomFood.fromJson(Map<String, dynamic> json) {
    final String? unit = (json['servingUnitName'] as Object?) == null
        ? null
        : jStr(json['servingUnitName']);
    return CustomFood(
      id: jStr(json['id']),
      name: jStr(json['name']),
      calories: jNum(json['calories']),
      protein: jNum(json['protein']),
      carbs: jNum(json['carbs']),
      fats: jNum(json['fats']),
      sodium: jNum(json['sodium']),
      servingSizeGrams: jNum(json['servingSizeGrams'], 100),
      servingUnitName: (unit == null || unit.isEmpty) ? null : unit,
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
        'servingSizeGrams': servingSizeGrams,
        if (servingUnitName != null) 'servingUnitName': servingUnitName,
      };
}
