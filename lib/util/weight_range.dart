// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import '../models/weight_entry.dart';
import 'dates.dart';

/// The chart period. All is the default so an existing history looks the same
/// on the first visit.
enum WeightPeriod { month, threeMonths, year, all }

extension WeightPeriodLabel on WeightPeriod {
  String get label => switch (this) {
    WeightPeriod.month => '1M',
    WeightPeriod.threeMonths => '3M',
    WeightPeriod.year => '1Y',
    WeightPeriod.all => 'ALL',
  };

  int get days => switch (this) {
    WeightPeriod.month => 30,
    WeightPeriod.threeMonths => 90,
    WeightPeriod.year => 365,
    WeightPeriod.all => 0,
  };
}

/// Entries inside the period, oldest first. A date-only comparison keeps the
/// cutoff stable regardless of the current clock time.
List<WeightEntry> weightsForPeriod(
  List<WeightEntry> weights,
  WeightPeriod period, {
  DateTime? now,
}) {
  if (period == WeightPeriod.all || weights.isEmpty) return weights;
  final DateTime today = now ?? DateTime.now();
  final DateTime cutoff = DateTime(
    today.year,
    today.month,
    today.day,
  ).subtract(Duration(days: period.days));
  return weights
      .where((WeightEntry entry) => !parseDateKey(entry.date).isBefore(cutoff))
      .toList(growable: false);
}
