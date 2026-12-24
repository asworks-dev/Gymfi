// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/models/day_summary.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/screens/history_screen.dart';
import 'package:gymfi_flutter/sheets/share_sheet.dart';
import 'package:gymfi_flutter/services/key_vault.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/theme/app_theme.dart';
import 'package:gymfi_flutter/widgets/share_cards.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _dayKey(DateTime d) {
  final String month = d.month.toString().padLeft(2, '0');
  final String day = d.day.toString().padLeft(2, '0');
  return '${d.year}-$month-$day';
}

Future<AppState> _state() async {
  final DateTime now = DateTime.now();
  final String dayOne = _dayKey(now);
  final String dayTwo = _dayKey(now.subtract(const Duration(days: 1)));
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppState state = await AppState.bootstrap(vault: MemoryKeyVault());
  state.saveSettings(
    state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
  );
  state.workoutLogs = <WorkoutLog>[
    WorkoutLog(
      id: 'log-1',
      date: dayOne,
      dayId: 'push',
      dayTitle: 'Push',
      exercises: const <Exercise>[
        Exercise(
          id: 'bench',
          name: 'Bench',
          sets: 3,
          reps: '8',
          weight: 60,
          unit: 'kg',
          performedSets: <PerformedSet>[
            PerformedSet(weight: 60, reps: 8),
            PerformedSet(weight: 65, reps: 8),
            PerformedSet(weight: 70, reps: 8),
          ],
        ),
      ],
    ),
  ];
  state.daySummaries = <DaySummary>[
    DaySummary(
      date: dayOne,
      calories: 1800,
      protein: 120,
      meals: <DaySummaryMeal>[
        DaySummaryMeal(
          name: 'Rice bowl',
          amount: 250,
          amountType: 'grams',
          calories: 1800,
          protein: 120,
        ),
      ],
      closedAt: 1,
    ),
    DaySummary(
      date: dayTwo,
      calories: 0,
      protein: 0,
      meals: <DaySummaryMeal>[],
      closedAt: 1,
    ),
  ];
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('history lists a closed day and opens its foods', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: const HistoryScreen(),
        ),
      ),
    );
    await tester.pump();

    final Key summaryKey = ValueKey<String>(
      'history-summary-${_dayKey(DateTime.now())}',
    );
    expect(find.byKey(summaryKey), findsOneWidget);
    await tester.tap(find.byKey(summaryKey));
    await tester.pumpAndSettle();

    expect(find.text('Rice bowl'.toUpperCase()), findsWidgets);
    expect(find.text('1800'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
  });

  testWidgets('the food share card shows foods, calories and protein', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: Scaffold(
            body: Center(
              child: ShareCard(kind: ShareKind.food, state: state),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('NUTRITION HISTORY'), findsOneWidget);
    expect(find.text('LAST 7 DAYS'), findsOneWidget);
    expect(find.textContaining('RICE BOWL'), findsOneWidget);
    expect(find.text('1800 KCAL'), findsOneWidget);
    expect(find.text('120 G'), findsOneWidget);
    expect(find.text('NO MEALS'), findsWidgets);
    expect(find.textContaining('BENCH 3×8 @ 60/65/70 KG'), findsOneWidget);
  });

  testWidgets('the food share card renders a 30-day range with loads', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: Scaffold(
            body: Center(
              child: ShareCard(kind: ShareKind.food, state: state, days: 30),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('LAST 30 DAYS'), findsOneWidget);
    expect(find.textContaining('BENCH 3×8 @ 60/65/70 KG'), findsOneWidget);
  });

  testWidgets('the share sheet switches the food range to 30 days', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: const Scaffold(body: ShareSheet(initialKind: ShareKind.food)),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('LAST 7 DAYS'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('share-range-30')));
    await tester.pumpAndSettle();
    expect(find.text('LAST 30 DAYS'), findsOneWidget);
    expect(find.textContaining('BENCH 3×8 @ 60/65/70 KG'), findsOneWidget);
  });
}
