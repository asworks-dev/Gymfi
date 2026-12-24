// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/user_settings.dart';
import 'package:gymfi_flutter/models/weight_entry.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/util/mini_pdf.dart';
import 'package:gymfi_flutter/util/report_data.dart';

Exercise _exercise(String name, {int sets = 3, double weight = 100}) => Exercise(
      id: name,
      name: name,
      sets: sets,
      reps: '10',
      weight: weight,
      unit: 'kg',
    );

WorkoutLog _log(String date, List<Exercise> exercises) => WorkoutLog(
      id: date,
      date: date,
      dayId: 'd1',
      dayTitle: 'Push Day',
      exercises: exercises,
    );

FoodEntry _food(String name, DateTime at, double kcal, double protein) => FoodEntry(
      id: '$name-${at.millisecondsSinceEpoch}',
      name: name,
      calories: kcal,
      protein: protein,
      carbs: 40,
      fats: 10,
      sodium: 0.2,
      amount: 1,
      amountType: 'serving',
      timestamp: at.millisecondsSinceEpoch,
    );

void main() {
  final List<WorkoutLog> logs = <WorkoutLog>[
    // Baseline before the period, so the December best counts as a record.
    _log('2026-11-20', <Exercise>[_exercise('Bench Press')]),
    _log('2026-12-01', <Exercise>[_exercise('Bench Press'), _exercise('Fly', sets: 4)]),
    _log('2026-12-08', <Exercise>[_exercise('Bench Press', sets: 4, weight: 110)]),
  ];
  final List<FoodEntry> food = <FoodEntry>[
    _food('Oats', DateTime(2026, 12, 8, 8), 420, 32),
    _food('Chicken', DateTime(2026, 12, 8, 13), 600, 55),
  ];
  final List<WeightEntry> weights = <WeightEntry>[
    WeightEntry(id: 'w1', date: '2026-12-01', weight: 80.4, unit: 'kg'),
    WeightEntry(id: 'w2', date: '2026-12-08', weight: 79.8, unit: 'kg'),
  ];

  ReportData build(ReportKind kind) => ReportData.build(
        kind: kind,
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 8),
        workoutLogs: logs,
        foodLogs: food,
        weights: weights,
        settings: const UserSettings(
          name: 'Ardit',
          dailyCalories: 2500,
          dailyProtein: 150,
        ),
      );

  group('report data', () {
    test('counts sessions, sets, volume and records in the period', () {
      final ReportData data = build(ReportKind.summary);
      expect(data.sessions.length, 2);
      expect(data.trainingDays, 2);
      expect(data.totalSets, 11);
      expect(data.totalVolumeKg, closeTo(7000 + 4400, 0.001));
      expect(data.totalPrs, 1);
      expect(data.volumeLabel, '11.4k kg');
      expect(data.records.first.name, 'Bench Press');
      expect(data.records.first.kg, 110);
    });

    test('splits nutrition by day and averages logged days only', () {
      final ReportData data = build(ReportKind.nutrition);
      expect(data.nutritionDays.length, 1);
      expect(data.mealCount, 2);
      expect(data.averageKcal, 1020);
      expect(data.averageProtein, 87);
      expect(data.nutritionDays.first.meals.length, 2);
    });

    test('finds the body weight change inside the range', () {
      final ReportData data = build(ReportKind.summary);
      expect(data.weightFrom, closeTo(80.4, 0.001));
      expect(data.weightTo, closeTo(79.8, 0.001));
    });

    test('the summary keeps records and averages but not every set', () {
      final String markdown = build(ReportKind.summary).markdown();
      expect(markdown, contains('## Best ever (all history)'));
      expect(markdown, contains('- Avg sets / workout: 5.5'));
      expect(markdown, isNot(contains('### ')));
    });

    test('the nutrition report lists every meal for a dietitian', () {
      final String markdown = build(ReportKind.nutrition).markdown();
      expect(markdown, contains('Oats: 420 kcal / 32P'));
      expect(markdown, contains('Chicken: 600 kcal / 55P'));
      expect(markdown, isNot(contains('Bench Press')));
    });

    test('training reports list every exercise', () {
      final String markdown = build(ReportKind.training).markdown();
      expect(markdown, contains('GymFi Training report'));
      expect(markdown, contains('Bench Press 4 × 10 @ 110 kg'));
      expect(markdown, isNot(contains('Oats')));
    });

    test('the everything report joins training, nutrition and body', () {
      final ReportData data = build(ReportKind.full);
      final String markdown = data.markdown();
      expect(markdown, contains('## Training'));
      expect(markdown, contains('## Nutrition'));
      expect(markdown, contains('Oats: 420 kcal / 32P'));
      expect(markdown, contains('## Body'));
      expect(data.highlights.any(((String, String) row) => row.$1 == 'Body weight'), isTrue);
    });

    test('csv escapes commas and keeps labelled sections', () {
      final String csv = build(ReportKind.full).csv();
      expect(csv, contains('# Summary'));
      expect(csv, contains('# Workouts'));
      expect(csv, contains('# Meals'));
      expect(csv, contains('2026-12-08,Push Day'));
      expect(csv, contains('Nutrition days'));
    });
  });

  group('mini pdf', () {
    test('writes a structurally valid document', () {
      final List<PdfLine> lines = <PdfLine>[
        const PdfLine('At a glance', bold: true, size: 12),
        const PdfLine('Volume: 10.0k kg'),
      ];
      final String text = latin1.decode(
        buildPdf(title: 'GymFi Summary', subtitle: 'Period: Dec 1 - Dec 8', lines: lines),
      );
      expect(text.startsWith('%PDF-1.4'), isTrue);
      expect(text.trimRight().endsWith('%%EOF'), isTrue);
      expect(text, contains('/Type /Pages'));
      expect(text, contains('/Count 1'));
      expect(text, contains('GymFi Summary'));

      final RegExpMatch? startxref = RegExp(r'startxref\n(\d+)').firstMatch(text);
      expect(startxref, isNotNull);
      final int offset = int.parse(startxref!.group(1)!);
      expect(text.substring(offset, offset + 4), 'xref');
    });

    test('breaks long reports across pages', () {
      final List<PdfLine> lines = <PdfLine>[
        for (int i = 0; i < 180; i++) PdfLine('Row $i with some text to fill the page'),
      ];
      final String text = latin1.decode(
        buildPdf(title: 'GymFi Everything', subtitle: 'Period', lines: lines),
      );
      final RegExpMatch? count = RegExp(r'/Count (\d+)').firstMatch(text);
      expect(count, isNotNull);
      expect(int.parse(count!.group(1)!), greaterThan(1));
      expect(text, contains('page 2 of'));
      expect(text.trimRight().endsWith('%%EOF'), isTrue);
    });

    test('transliterates punctuation the base fonts cannot draw', () {
      expect(pdfSafe('Bench · Press — 100°'), 'Bench - Press - 100 deg');
      expect(pdfSafe('Ünïcode ✓'), 'Ünïcode v');
    });
  });
}
