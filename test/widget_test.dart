// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/screens/root_shell.dart';
import 'package:gymfi_flutter/screens/strength_screen.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/widgets/activity_heatmap.dart';
import 'package:gymfi_flutter/widgets/month_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _freshState() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  return AppState.bootstrap();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('onboarding walks seven steps and saves the profile', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _freshState();
    await tester.pumpWidget(GymFiApp(state: state));

    expect(find.text('What should we call you?'), findsOneWidget);
    expect(find.text('CURRENT PROGRESS'), findsNothing);
    for (int i = 0; i < 7; i++) {
      expect(find.byKey(ValueKey<String>('step-bar-$i')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey<String>('step-bar-7')), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'Ardit');
    await tester.pump();
    await tester.tap(find.text('NEXT'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Put a face to your profile'), findsOneWidget);
    await tester.tap(find.text('LATER'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text("What's your goal?"), findsOneWidget);
    await tester.tap(find.text('Build muscle'));
    await tester.pump();
    await tester.tap(find.text('NEXT'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Kilos or pounds?'), findsOneWidget);
    await tester.tap(find.text('lb'));
    await tester.pump();
    await tester.tap(find.text('NEXT'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('A few numbers'), findsOneWidget);
    await tester.tap(find.text('NEXT'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('How often do you train?'), findsOneWidget);
    await tester.tap(find.text('6'));
    await tester.pump();
    await tester.tap(find.text('NEXT'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Calories & protein'), findsOneWidget);
    await tester.tap(find.text('START TRACKING'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('CURRENT PROGRESS'), findsOneWidget);
    expect(state.settings.name, 'Ardit');
    expect(state.settings.onboardingComplete, isTrue);
    expect(state.settings.unit, 'lb');
    expect(state.settings.goal, 'build');
    expect(state.settings.weeklyGoal, 6);
    expect(state.weightEntries, hasLength(1));
    expect(state.weightEntries.single.weight, closeTo(75, 0.001));
  });

  testWidgets('photo step can be skipped', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _freshState();
    await tester.pumpWidget(GymFiApp(state: state));

    await tester.enterText(find.byType(TextField).first, 'Ardit');
    await tester.pump();
    await tester.tap(find.text('NEXT'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Put a face to your profile'), findsOneWidget);
    expect(find.text('Add a photo'), findsOneWidget);
    expect(find.text('LATER'), findsOneWidget);

    await tester.tap(find.text('LATER'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text("What's your goal?"), findsOneWidget);
  });

  testWidgets('fuel dashboard shows targets and quick actions', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(
      state.settings.copyWith(
        name: 'Ardit',
        dailyCalories: 2500,
        dailyProtein: 150,
      ),
    );
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('CURRENT PROGRESS'), findsOneWidget);
    expect(find.text('Quick Search Food'), findsOneWidget);
    expect(find.text('AI Assistant'), findsOneWidget);
    expect(find.text('RECENT MEALS'), findsOneWidget);
    expect(find.text('AWAITING FIRST FUEL...'), findsOneWidget);
  });

  testWidgets('the quick search card has no drop shadow', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(state.settings.copyWith(name: 'Ardit'));
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));

    final Ink ink = tester.widget<Ink>(
      find.byKey(const ValueKey<String>('quick-search-card')),
    );
    final BoxDecoration decoration = ink.decoration! as BoxDecoration;
    expect(decoration.boxShadow, isNull);
  });

  testWidgets('navigation reaches training and stats', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(state.settings.copyWith(name: 'Ardit'));
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey<String>('nav-train')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Build your week'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('nav-stats')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('YOUR GOAL'), findsOneWidget);
    expect(find.text('WEIGHT TREND'), findsOneWidget);
  });

  testWidgets('a page swap fades in fast', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(state.settings.copyWith(name: 'Ardit'));
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));

    final Finder swap = find.byKey(const ValueKey<String>('page-swap'));
    expect(swap, findsOneWidget);
    expect(tester.widget<FadeTransition>(swap).opacity.value, 1.0);

    await tester.tap(find.byKey(const ValueKey<String>('nav-ranks')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final double mid = tester.widget<FadeTransition>(swap).opacity.value;
    expect(mid, greaterThan(0.0));
    expect(mid, lessThan(1.0));

    // The swap settles well inside the 300 ms budget.
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.widget<FadeTransition>(swap).opacity.value, 1.0);
    expect(find.text('Your rank'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // The pages are built once and kept, so a tap on the bar does not rebuild
    // the heavy ones you are not looking at.
    final Finder ranksFinder = find.byType(StrengthScreen, skipOffstage: false);
    final StrengthScreen ranks = tester.widget<StrengthScreen>(ranksFinder);
    await tester.tap(find.byKey(const ValueKey<String>('nav-stats')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      identical(tester.widget<StrengthScreen>(ranksFinder), ranks),
      isTrue,
    );
  });

  testWidgets('onboarding needs a name and a goal', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _freshState();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump();

    // No name yet: Next must not leave the first step.
    await tester.tap(find.text('NEXT'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('What should we call you?'), findsOneWidget);
    expect(find.text('Type your name to continue'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Ardit');
    await tester.pump();
    await tester.tap(find.text('NEXT'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Put a face to your profile'), findsOneWidget);

    // The photo is optional.
    await tester.tap(find.text('LATER'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text("What's your goal?"), findsOneWidget);

    // No goal picked yet: Next must not leave the goal step.
    await tester.tap(find.text('NEXT'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text("What's your goal?"), findsOneWidget);
    expect(find.text('Pick a goal to continue'), findsOneWidget);

    await tester.tap(find.text('Build muscle'));
    await tester.pump();
    await tester.tap(find.text('NEXT'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Kilos or pounds?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the bottom bar keeps the five pages', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(state.settings.copyWith(name: 'Ardit'));
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));

    for (final String key in <String>[
      'nav-fuel',
      'nav-consistency',
      'nav-train',
      'nav-ranks',
      'nav-stats',
    ]) {
      expect(find.byKey(ValueKey<String>(key)), findsOneWidget, reason: key);
    }
    // The bar keeps the reference type: names in title case, no uppercase tabs.
    expect(find.text('FUEL'), findsNothing);
    expect(find.text('RANKS'), findsNothing);
    expect(find.text('STATS'), findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('nav-stats')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('WEIGHT TREND'), findsOneWidget);
  });

  testWidgets('the pill opens the page you tap', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(state.settings.copyWith(name: 'Ardit'));
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 400));

    const Map<String, String> pages = <String, String>{
      'nav-fuel': 'Fuel',
      'nav-consistency': 'Consistency',
      'nav-train': 'Train',
      'nav-ranks': 'Ranks',
      'nav-stats': 'Stats',
    };

    Finder nameInBar(String label) => find.descendant(
      of: find.byType(BottomNavBar),
      matching: find.text(label),
    );

    for (final MapEntry<String, String> page in pages.entries) {
      await tester.tap(find.byKey(ValueKey<String>(page.key)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      for (final String label in pages.values) {
        expect(
          nameInBar(label),
          label == page.value ? findsOneWidget : findsNothing,
          reason: '${page.key} -> $label',
        );
      }
      expect(tester.takeException(), isNull, reason: page.key);
    }

    // The longest name on a narrow phone: the pill must shrink, not overflow.
    tester.view.physicalSize = const Size(360, 740);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey<String>('nav-consistency')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(nameInBar('Consistency'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: '360 px width');
  });

  testWidgets('split setup follows the weekly goal', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(
      state.settings.copyWith(
        name: 'Ardit',
        weeklyGoal: 5,
        onboardingComplete: true,
      ),
    );
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey<String>('nav-train')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Build your week'), findsOneWidget);
    expect(find.text('YOUR GOAL · 5 SESSIONS A WEEK'), findsOneWidget);
    expect(find.text('PUSH DAY'), findsWidgets);
    expect(find.text('REST'), findsWidgets);

    await tester.tap(find.text('BUILD MY WEEK'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(state.workoutSplit.days, hasLength(5));
    expect(state.workoutSplit.isConfigured, isTrue);
    expect(state.routine.trainingDayCount, 5);
    expect(state.routine.isRestAt(3), isTrue);
    expect(state.routine.isRestAt(6), isTrue);
  });

  testWidgets('training strip adds a day', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(
      state.settings.copyWith(
        name: 'Ardit',
        weeklyGoal: 3,
        onboardingComplete: true,
      ),
    );
    state.setSplit(
      const WorkoutSplit(
        name: 'Matched',
        isConfigured: true,
        days: <WorkoutDay>[
          WorkoutDay(id: 'p', title: 'Push Day', exercises: <Exercise>[]),
          WorkoutDay(id: 'pl', title: 'Pull Day', exercises: <Exercise>[]),
          WorkoutDay(id: 'l', title: 'Leg Day', exercises: <Exercise>[]),
        ],
      ),
    );
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey<String>('nav-train')));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey<String>('train-edit-day')));
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('train-add-day')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('train-add-day')));
    await tester.pump();
    expect(find.text('ADD A DAY'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'Arms');
    await tester.tap(find.text('ADD'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(state.workoutSplit.days, hasLength(4));
    expect(state.workoutSplit.days.last.title, 'Arms');
  });

  testWidgets('stats follows the unit chosen in settings', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(
      state.settings.copyWith(
        name: 'Ardit',
        unitSystem: 'lb',
        onboardingComplete: true,
      ),
    );
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey<String>('nav-stats')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('LB'), findsWidgets);
    expect(find.text('LBS'), findsNothing);

    await tester.tap(find.byIcon(Icons.settings_rounded).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.byKey(const ValueKey<String>('settings-units')),
      findsOneWidget,
    );
    await tester.tap(find.text('KG'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(state.settings.unit, 'kg');
  });

  testWidgets('a logged meal appears on the dashboard', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(state.settings.copyWith(name: 'Ardit'));
    state.addLogs(<FoodDraft>[
      const FoodDraft(
        name: 'Protein Oats',
        amount: 1,
        amountType: 'bowl',
        calories: 420,
        protein: 32,
        carbs: 54,
        fats: 8,
        sodium: 120,
      ),
    ]);

    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('PROTEIN OATS'), findsOneWidget);
    expect(find.text('420'), findsWidgets);
  });

  testWidgets('today page carries the focus card, week strip and week stats', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(
      state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
    );
    state.setSplit(
      const WorkoutSplit(
        name: 'Matched',
        isConfigured: true,
        days: <WorkoutDay>[
          WorkoutDay(id: 'push', title: 'Push Day', exercises: <Exercise>[]),
        ],
      ),
    );
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byIcon(Icons.calendar_month_rounded));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text("TODAY'S FOCUS"), findsOneWidget);
    expect(find.text('PUSH DAY'), findsOneWidget);
    expect(find.text('START WORKOUT'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('consistency-day-0')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('consistency-day-6')),
      findsOneWidget,
    );
    expect(find.text('VOLUME'), findsOneWidget);
    expect(find.text('SETS'), findsOneWidget);
    expect(find.text('PRS'), findsOneWidget);

    await tester.tap(find.text('START WORKOUT'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('NO EXERCISES IN THIS DAY YET'), findsOneWidget);
  });

  testWidgets('see all opens progress with the muscle map and the new actions', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(
      state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
    );
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byIcon(Icons.calendar_month_rounded));
    await tester.pump(const Duration(milliseconds: 300));

    final Finder seeAll = find.byKey(
      const ValueKey<String>('activity-see-all'),
    );
    await tester.ensureVisible(seeAll);
    await tester.pump();
    await tester.tap(seeAll);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('PROGRESS'), findsOneWidget);
    // Nav label, the Consistency header and this page's card all say it.
    expect(find.text('CONSISTENCY'), findsWidgets);
    expect(find.text('MUSCLE MAP'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('progress-share')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('progress-history')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('progress-report')),
      findsOneWidget,
    );
    // The colour swatches used to sit here; the setting is not in this header.
    expect(find.byKey(const ValueKey<String>('tone-green')), findsNothing);

    final Finder muscleToggle = find.byKey(
      const ValueKey<String>('muscle-sets-toggle'),
    );
    await tester.ensureVisible(muscleToggle);
    await tester.pump();
    await tester.tap(muscleToggle);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('SETS PER MUSCLE'), findsOneWidget);
    expect(find.text('BICEPS'), findsOneWidget);
  });

  testWidgets('heat colour lives under the activity grid and persists', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(
      state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
    );
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byIcon(Icons.calendar_month_rounded));
    await tester.pump(const Duration(milliseconds: 300));

    final Finder picker = find.byKey(
      const ValueKey<String>('heat-tone-picker'),
    );
    await tester.ensureVisible(picker);
    await tester.pump();
    await tester.tap(picker);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byKey(const ValueKey<String>('tone-blue')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(state.settings.heatTone, 'blue');
  });

  testWidgets('history fills every session day in the month calendar', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(
      state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
    );
    state.workoutLogs = <WorkoutLog>[
      for (final String date in <String>[
        '2026-12-08',
        '2026-12-07',
        '2026-12-05',
        '2026-12-03',
      ])
        WorkoutLog(
          id: date,
          date: date,
          dayId: 'push',
          dayTitle: 'Push Day',
          exercises: <Exercise>[
            const Exercise(
              id: 'e',
              name: 'Bench Press',
              sets: 3,
              reps: '8',
              weight: 80,
              unit: 'kg',
            ),
          ],
        ),
    ];
    state.setSplit(state.workoutSplit);
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byIcon(Icons.calendar_month_rounded));
    await tester.pump(const Duration(milliseconds: 300));
    final Finder seeAll = find.byKey(
      const ValueKey<String>('activity-see-all'),
    );
    await tester.ensureVisible(seeAll);
    await tester.tap(seeAll);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey<String>('progress-history')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('HISTORY'), findsOneWidget);
    final Iterable<Container> filled = tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(MonthCalendar),
            matching: find.byType(Container),
          ),
        )
        .where((Container container) {
          final Decoration? decoration = container.decoration;
          return decoration is BoxDecoration &&
              decoration.shape == BoxShape.circle &&
              decoration.color == AppColors.light.primary;
        });
    expect(filled.length, 4);
  });

  testWidgets('progress carries the activity grid and the day streak', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(
      state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
    );
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byIcon(Icons.calendar_month_rounded));
    await tester.pump(const Duration(milliseconds: 300));
    final Finder seeAll = find.byKey(
      const ValueKey<String>('activity-see-all'),
    );
    await tester.ensureVisible(seeAll);
    await tester.tap(seeAll);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final Finder card = find.byKey(const ValueKey<String>('progress-activity'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.byType(YearHeatmap)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.textContaining('DAY STREAK')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('ACTIVITY')),
      findsOneWidget,
    );
  });

  testWidgets('activity grid opens at the current month and scrolls back', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap();
    state.saveSettings(
      state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
    );
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byIcon(Icons.calendar_month_rounded));
    await tester.pump(const Duration(milliseconds: 300));

    final Finder grid = find.byType(YearHeatmap);
    await tester.ensureVisible(grid);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final Scrollable scrollable = tester.widget<Scrollable>(
      find.descendant(of: grid, matching: find.byType(Scrollable)).first,
    );
    final double before = scrollable.controller!.offset;
    // December sits at the far right of the year, so the grid opens scrolled.
    if (DateTime.now().month >= 3) {
      expect(before, greaterThan(0));
    }

    await tester.drag(grid, const Offset(260, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(scrollable.controller!.offset, lessThan(before));
  });
}
