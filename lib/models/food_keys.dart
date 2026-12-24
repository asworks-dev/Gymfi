// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'json_helpers.dart';

/// User-supplied food database keys.
///
/// Two of the three databases need a key:
/// * USDA FoodData Central;
/// * Spoonacular.
///
/// Open Food Facts is open data and needs none. Keys stay on the device and
/// are deliberately excluded from backups, like the AI keys.
class FoodKeys {
  const FoodKeys({this.usda = '', this.spoonacular = ''});

  final String usda;
  final String spoonacular;

  bool get isEmpty => usda.trim().isEmpty && spoonacular.trim().isEmpty;

  FoodKeys copyWith({String? usda, String? spoonacular}) {
    return FoodKeys(
      usda: usda ?? this.usda,
      spoonacular: spoonacular ?? this.spoonacular,
    );
  }

  factory FoodKeys.fromJson(Map<String, dynamic> json) => FoodKeys(
    usda: jStr(json['usda']),
    spoonacular: jStr(json['spoonacular']),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'usda': usda,
    'spoonacular': spoonacular,
  };
}
