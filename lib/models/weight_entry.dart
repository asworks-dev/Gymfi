// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'json_helpers.dart';

class WeightEntry {
  const WeightEntry({
    required this.id,
    required this.date,
    required this.weight,
    required this.unit,
  });

  final String id;

  /// `yyyy-MM-dd`.
  final String date;
  final double weight;

  /// `kg` or `lbs` – label only, exactly like the web app.
  final String unit;

  WeightEntry copyWith({double? weight, String? unit}) {
    return WeightEntry(
      id: id,
      date: date,
      weight: weight ?? this.weight,
      unit: unit ?? this.unit,
    );
  }

  factory WeightEntry.fromJson(Map<String, dynamic> json) {
    final String unit = jStr(json['unit'], 'kg');
    return WeightEntry(
      id: jStr(json['id']),
      date: jStr(json['date']),
      weight: jNum(json['weight']),
      unit: unit == 'lbs' ? 'lbs' : 'kg',
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'date': date,
        'weight': weight,
        'unit': unit,
      };
}
