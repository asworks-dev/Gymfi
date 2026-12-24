// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import '../models/food_entry.dart';
import '../models/user_settings.dart';
import '../models/weight_entry.dart';
import '../models/workout.dart';
import 'dates.dart';
import 'mini_pdf.dart';
import 'training_stats.dart';
import 'units.dart';

/// Which slice of the app a report covers.
enum ReportKind { summary, training, nutrition, full }

String reportKindLabel(ReportKind kind) => switch (kind) {
      ReportKind.summary => 'Summary',
      ReportKind.training => 'Training',
      ReportKind.nutrition => 'Nutrition',
      ReportKind.full => 'Everything',
    };

String reportKindHint(ReportKind kind) => switch (kind) {
      ReportKind.summary => 'Period at a glance, totals, records and averages',
      ReportKind.training => 'Every workout with its sets — for a coach',
      ReportKind.nutrition => 'Goals, daily totals and every meal — for a dietitian',
      ReportKind.full => 'Training, nutrition and body, day by day',
    };

class ReportRecord {
  const ReportRecord({required this.name, required this.kg, required this.date});

  final String name;
  final double kg;
  final String date;
}

class NutritionDay {
  const NutritionDay({
    required this.date,
    required this.totals,
    required this.meals,
  });

  final DateTime date;
  final MacroTotals totals;
  final List<FoodEntry> meals;
}

/// Everything the report screen, the PDF, the Markdown copy and the CSV export
/// need, computed once from the saved history.
class ReportData {
  ReportData._({
    required this.kind,
    required this.from,
    required this.to,
    required this.unit,
    required this.settings,
    required this.sessions,
    required this.allLogs,
    required this.upTo,
    required this.nutritionDays,
    required this.weights,
  });

  factory ReportData.build({
    required ReportKind kind,
    required DateTime from,
    required DateTime to,
    required List<WorkoutLog> workoutLogs,
    required List<FoodEntry> foodLogs,
    required List<WeightEntry> weights,
    required UserSettings settings,
  }) {
    final DateTime start = startOfDay(from);
    final DateTime end = startOfDay(to);
    final List<WorkoutLog> sessions =
        logsBetween(workoutLogs, start, end).toList()
          ..sort((WorkoutLog a, WorkoutLog b) => a.date.compareTo(b.date));

    final Map<String, List<FoodEntry>> byDay = <String, List<FoodEntry>>{};
    for (final FoodEntry entry in foodLogs) {
      final DateTime day = startOfDay(entry.dateTime);
      if (day.isBefore(start) || day.isAfter(end)) continue;
      byDay.putIfAbsent(dateKeyOf(day), () => <FoodEntry>[]).add(entry);
    }
    final List<String> dayKeys = byDay.keys.toList()..sort();
    final List<NutritionDay> days = <NutritionDay>[
      for (final String key in dayKeys)
        NutritionDay(
          date: parseDateKey(key),
          totals: MacroTotals.of(byDay[key]!),
          meals: byDay[key]!..sort(
              (FoodEntry a, FoodEntry b) => a.timestamp.compareTo(b.timestamp)),
        ),
    ];

    final List<WeightEntry> inRange = weights.where((WeightEntry entry) {
      final DateTime day = parseDateKey(entry.date);
      return !day.isBefore(start) && !day.isAfter(end);
    }).toList()
      ..sort((WeightEntry a, WeightEntry b) => a.date.compareTo(b.date));

    return ReportData._(
      kind: kind,
      from: start,
      to: end,
      unit: settings.unit,
      settings: settings,
      sessions: sessions,
      allLogs: workoutLogs,
      upTo: end,
      nutritionDays: days,
      weights: inRange,
    );
  }

  final ReportKind kind;
  final DateTime from;
  final DateTime to;
  final String unit;
  final UserSettings settings;
  final List<WorkoutLog> sessions;
  final List<WorkoutLog> allLogs;

  /// Nothing after this date counts towards records.
  final DateTime upTo;
  final List<NutritionDay> nutritionDays;
  final List<WeightEntry> weights;

  bool get isEmpty =>
      sessions.isEmpty && nutritionDays.isEmpty && weights.isEmpty;

  String get periodLabel => dateRangeLabel(from, to);

  int get totalSets =>
      sessions.fold<int>(0, (int sum, WorkoutLog log) => sum + sessionSets(log));

  double get totalVolumeKg => sessions.fold<double>(
      0, (double sum, WorkoutLog log) => sum + sessionVolumeKg(log));

  int get trainingDays =>
      sessions.map((WorkoutLog log) => log.date).toSet().length;

  int get totalPrs => prsBetween(allLogs, from, to);

  int get minutes => totalSets * kMinutesPerSet;

  int get mealCount => nutritionDays.fold<int>(
      0, (int sum, NutritionDay day) => sum + day.meals.length);

  double get averageKcal => nutritionDays.isEmpty
      ? 0
      : nutritionDays.fold<double>(
              0, (double sum, NutritionDay d) => sum + d.totals.calories) /
          nutritionDays.length;

  double get averageProtein => nutritionDays.isEmpty
      ? 0
      : nutritionDays.fold<double>(
              0, (double sum, NutritionDay d) => sum + d.totals.protein) /
          nutritionDays.length;

  double? get weightFrom => weights.isEmpty
      ? null
      : toKg(weights.first.weight, weights.first.unit);

  double? get weightTo => weights.isEmpty
      ? null
      : toKg(weights.last.weight, weights.last.unit);

  String get volumeLabel =>
      '${compactNumber(fromKg(totalVolumeKg, unit))} $unit';

  /// Best ever weight per exercise up to the end of the period.
  List<ReportRecord> get records {
    final Map<String, ReportRecord> best = <String, ReportRecord>{};
    for (final WorkoutLog log in allLogs) {
      final DateTime date = parseDateKey(log.date);
      if (date.isAfter(upTo)) continue;
      for (final Exercise exercise in log.exercises) {
        final String key = exercise.name.trim().toLowerCase();
        if (key.isEmpty) continue;
        for (final PerformedSet set in performedSetsOf(exercise)) {
          final double kg = toKg(set.weight, exercise.unit);
          if (kg <= 0) continue;
          final ReportRecord? previous = best[key];
          if (previous == null || kg > previous.kg) {
            best[key] = ReportRecord(name: exercise.name, kg: kg, date: log.date);
          }
        }
      }
    }
    final List<ReportRecord> out = best.values.toList()
      ..sort((ReportRecord a, ReportRecord b) => b.kg.compareTo(a.kg));
    return out.take(8).toList();
  }

  /// Compact numbers for the report screen preview.
  List<(String, String)> get highlights {
    final List<(String, String)> out = <(String, String)>[];
    if (kind != ReportKind.nutrition) {
      out.add(('Workouts', '${sessions.length}'));
      out.add(('Training days', '$trainingDays'));
      out.add(('Sets', '$totalSets'));
      out.add(('Volume', volumeLabel));
      out.add(('Personal records', '$totalPrs'));
      out.add(('Time · est.', minutesLabel(minutes)));
      if (sessions.isNotEmpty) {
        out.add((
          'Avg sets / workout',
          (totalSets / sessions.length).toStringAsFixed(1),
        ));
      }
    }
    if (kind == ReportKind.nutrition || kind == ReportKind.full) {
      out.add(('Nutrition days', '${nutritionDays.length}'));
      out.add((
        'Avg intake / logged day',
        nutritionDays.isEmpty ? '—' : '${averageKcal.round()} kcal',
      ));
      out.add((
        'Avg protein / logged day',
        nutritionDays.isEmpty ? '—' : '${averageProtein.round()} g',
      ));
      out.add(('Meals', '$mealCount'));
    }
    final double? a = weightFrom;
    final double? b = weightTo;
    if (a != null && b != null) {
      out.add((
        'Body weight',
        '${trimNumber(fromKg(a, unit))} → ${trimNumber(fromKg(b, unit))} $unit',
      ));
    }
    return out;
  }

  String get pdfTitle => 'GymFi ${reportKindLabel(kind)}';

  /// Body lines for the PDF; the title and period are drawn by [buildPdf].
  List<PdfLine> pdfLines() {
    final List<PdfLine> out = <PdfLine>[];
    void heading(String text, {double size = 12, double gap = 14}) =>
        out.add(PdfLine(text.toUpperCase(), bold: true, size: size, spaceBefore: gap));
    void body(String text) => out.add(PdfLine(text));

    heading('At a glance', gap: 0);
    for (final (String label, String value) in highlights) {
      body('$label: $value');
    }

    if (kind != ReportKind.nutrition) {
      // A summary stays a summary; the every-set listing belongs to the
      // training and everything reports.
      if (kind != ReportKind.summary) {
        heading('Training');
        if (sessions.isEmpty) {
          body('No workouts in this period.');
        } else {
          for (final WorkoutLog log in sessions) {
            body(
              '${weekdayMonthDay(parseDateKey(log.date))} - ${log.dayTitle}  '
              '(${log.exercises.length} exercises, ${sessionSets(log)} sets, '
              '${compactNumber(fromKg(sessionVolumeKg(log), unit))} $unit)',
            );
            for (final Exercise exercise in log.exercises) {
              body(
                '   ${exercise.name}  ${exercise.sets} x ${exercise.reps} '
                '@ ${trimNumber(exercise.weight)} ${exercise.unit}',
              );
            }
          }
        }
      }
      final List<ReportRecord> best = records;
      if (best.isNotEmpty) {
        heading('Best ever (all history)');
        for (final ReportRecord record in best) {
          body(
            '${record.name}: ${formatWeight(record.kg, unit)} '
            '(${longDate(parseDateKey(record.date))})',
          );
        }
      }
    }

    if (kind == ReportKind.nutrition || kind == ReportKind.full) {
      heading('Nutrition');
      body(
        'Daily target: ${settings.dailyCalories} kcal, '
        '${settings.dailyProtein} g protein (${goalLabel(settings.goal)})',
      );
      if (nutritionDays.isEmpty) {
        body('No meals logged in this period.');
      } else {
        for (final NutritionDay day in nutritionDays) {
          body(
            '${weekdayMonthDay(day.date)}: ${day.totals.calories.round()} kcal - '
            '${day.totals.protein.round()}P - ${day.totals.carbs.round()}C - '
            '${day.totals.fats.round()}F - ${day.meals.length} meals',
          );
          // The dietitian report lists every meal, not just daily totals.
          for (final FoodEntry meal in day.meals) {
            body(
              '   ${meal.name}: ${meal.calories.round()} kcal / '
              '${meal.protein.round()}P',
            );
          }
        }
      }
    }

    if (kind != ReportKind.training && weights.isNotEmpty) {
      heading('Body');
      for (final WeightEntry entry in weights) {
        body(
          '${longDate(parseDateKey(entry.date))}: '
          '${formatWeight(toKg(entry.weight, entry.unit), unit)}',
        );
      }
    }
    return out;
  }

  String markdown() {
    final StringBuffer buffer = StringBuffer()
      ..writeln('# $pdfTitle report')
      ..writeln()
      ..writeln('Period: $periodLabel')
      ..writeln()
      ..writeln('## At a glance')
      ..writeln();
    for (final (String label, String value) in highlights) {
      buffer.writeln('- $label: $value');
    }
    buffer.writeln();

    if (kind != ReportKind.nutrition) {
      if (kind != ReportKind.summary) {
        buffer
          ..writeln('## Training')
          ..writeln();
        if (sessions.isEmpty) {
          buffer.writeln('No workouts in this period.');
        } else {
          for (final WorkoutLog log in sessions) {
            buffer
              ..writeln(
                '### ${weekdayMonthDay(parseDateKey(log.date))} — ${log.dayTitle}',
              )
              ..writeln(
                '- ${log.exercises.length} exercises · ${sessionSets(log)} sets · '
                '${compactNumber(fromKg(sessionVolumeKg(log), unit))} $unit',
              );
            for (final Exercise exercise in log.exercises) {
              buffer.writeln(
                '  - ${exercise.name} ${exercise.sets} × ${exercise.reps} '
                '@ ${trimNumber(exercise.weight)} ${exercise.unit}',
              );
            }
          }
        }
        buffer.writeln();
      }
      if (records.isNotEmpty) {
        buffer
          ..writeln('## Best ever (all history)')
          ..writeln();
        for (final ReportRecord record in records) {
          buffer.writeln(
            '- ${record.name}: ${formatWeight(record.kg, unit)} '
            'on ${longDate(parseDateKey(record.date))}',
          );
        }
        buffer.writeln();
      }
    }

    if (kind == ReportKind.nutrition || kind == ReportKind.full) {
      buffer
        ..writeln('## Nutrition')
        ..writeln()
        ..writeln(
          '- Goal: ${goalLabel(settings.goal)} — ${settings.dailyCalories} kcal, '
          '${settings.dailyProtein} g protein',
        );
      if (nutritionDays.isEmpty) {
        buffer.writeln('- No meals logged in this period.');
      } else {
        buffer
          ..writeln('- Days logged: ${nutritionDays.length}')
          ..writeln('- Average on logged days: ${averageKcal.round()} kcal, '
              '${averageProtein.round()} g protein')
          ..writeln();
        for (final NutritionDay day in nutritionDays) {
          buffer.writeln(
            '### ${weekdayMonthDay(day.date)} — '
            '${day.totals.calories.round()} kcal',
          );
          buffer.writeln(
            '- ${day.totals.protein.round()}P · ${day.totals.carbs.round()}C · '
            '${day.totals.fats.round()}F · ${day.meals.length} meals',
          );
          for (final FoodEntry meal in day.meals) {
            buffer.writeln(
              '  - ${meal.name}: ${meal.calories.round()} kcal / '
              '${meal.protein.round()}P',
            );
          }
        }
      }
      buffer.writeln();
    }

    if (kind != ReportKind.training && weights.isNotEmpty) {
      buffer
        ..writeln('## Body')
        ..writeln();
      for (final WeightEntry entry in weights) {
        buffer.writeln(
          '- ${longDate(parseDateKey(entry.date))}: '
          '${formatWeight(toKg(entry.weight, entry.unit), unit)}',
        );
      }
      buffer.writeln();
    }
    return buffer.toString().trimRight();
  }

  String csv() {
    final List<List<String>> tables = <List<String>>[];
    void table(String name, List<String> header, List<List<String>> rows) {
      tables.add(<String>['# $name', header.join(','), ...rows.map(_csvRow)]);
    }

    table(
      'Summary',
      <String>['Metric', 'Value'],
      <List<String>>[
        <String>['Period', periodLabel],
        <String>['Workouts', '${sessions.length}'],
        <String>['Training days', '$trainingDays'],
        <String>['Sets', '$totalSets'],
        <String>['Volume ($unit)', fromKg(totalVolumeKg, unit).round().toString()],
        <String>['Personal records', '$totalPrs'],
        <String>['Time (min)', '$minutes'],
        <String>['Nutrition days', '${nutritionDays.length}'],
        <String>['Average kcal / logged day', averageKcal.round().toString()],
        <String>['Average protein (g) / logged day', averageProtein.round().toString()],
        <String>['Meals', '$mealCount'],
        if (weightFrom != null && weightTo != null) ...<List<String>>[
          <String>['Weight from ($unit)', fromKg(weightFrom!, unit).toStringAsFixed(1)],
          <String>['Weight to ($unit)', fromKg(weightTo!, unit).toStringAsFixed(1)],
        ],
      ],
    );

    if (kind != ReportKind.nutrition) {
      table(
        'Workouts',
        <String>['Date', 'Day', 'Exercises', 'Sets', 'Volume ($unit)'],
        <List<String>>[
          for (final WorkoutLog log in sessions)
            <String>[
              log.date,
              log.dayTitle,
              '${log.exercises.length}',
              '${sessionSets(log)}',
              fromKg(sessionVolumeKg(log), unit).round().toString(),
            ],
        ],
      );
      table(
        'Exercises',
        <String>['Date', 'Exercise', 'Sets', 'Reps', 'Weight', 'Unit'],
        <List<String>>[
          for (final WorkoutLog log in sessions)
            for (final Exercise exercise in log.exercises)
              <String>[
                log.date,
                exercise.name,
                '${exercise.sets}',
                exercise.reps,
                trimNumber(exercise.weight),
                exercise.unit,
              ],
        ],
      );
      table(
        'Best ever (all history)',
        <String>['Exercise', 'Best ($unit)', 'Date'],
        <List<String>>[
          for (final ReportRecord record in records)
            <String>[
              record.name,
              fromKg(record.kg, unit).toStringAsFixed(1),
              record.date,
            ],
        ],
      );
    }

    if (kind == ReportKind.nutrition || kind == ReportKind.full) {
      table(
        'Nutrition days',
        <String>['Date', 'Calories', 'Protein', 'Carbs', 'Fats', 'Meals'],
        <List<String>>[
          for (final NutritionDay day in nutritionDays)
            <String>[
              dateKeyOf(day.date),
              day.totals.calories.round().toString(),
              day.totals.protein.round().toString(),
              day.totals.carbs.round().toString(),
              day.totals.fats.round().toString(),
              '${day.meals.length}',
            ],
        ],
      );
      table(
        'Meals',
        <String>['Date', 'Time', 'Food', 'Calories', 'Protein', 'Carbs', 'Fats'],
        <List<String>>[
          for (final NutritionDay day in nutritionDays)
            for (final FoodEntry meal in day.meals)
              <String>[
                dateKeyOf(day.date),
                clockTime(meal.dateTime),
                meal.name,
                meal.calories.round().toString(),
                meal.protein.round().toString(),
                meal.carbs.round().toString(),
                meal.fats.round().toString(),
              ],
        ],
      );
    }

    if (kind != ReportKind.training && weights.isNotEmpty) {
      table(
        'Body',
        <String>['Date', 'Weight ($unit)'],
        <List<String>>[
          for (final WeightEntry entry in weights)
            <String>[
              entry.date,
              fromKg(toKg(entry.weight, entry.unit), unit).toStringAsFixed(1),
            ],
        ],
      );
    }

    return tables.map((List<String> lines) => lines.join('\n')).join('\n\n');
  }

  static String _csvRow(List<String> cells) =>
      cells.map(_csvCell).join(',');

  static String _csvCell(String value) {
    // Spreadsheet programs treat a leading =, +, - or @ as a formula.
    // Prefix a quote so an exported food name cannot execute on open.
    final String safe = value.isNotEmpty && '=+-@−'.contains(value[0])
        ? "'$value"
        : value;
    if (safe.contains(',') || safe.contains('"') || safe.contains('\n')) {
      return '"${safe.replaceAll('"', '""')}"';
    }
    return safe;
  }
}
