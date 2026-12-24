// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/data/exercise_catalog.dart';
import 'package:gymfi_flutter/models/manual_lift.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/strength/profile_adapter.dart';
import 'package:gymfi_flutter/strength/ranking.dart';
import 'package:gymfi_flutter/strength/standards.dart';
import 'package:gymfi_flutter/util/muscles.dart';
import 'package:gymfi_flutter/widgets/muscle_glyph.dart';
import 'package:gymfi_flutter/widgets/rank_body_map.dart';
import 'package:gymfi_flutter/widgets/tier_style.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state({bool withBench = true}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppState state = await AppState.bootstrap();
  state.saveSettings(
    state.settings.copyWith(
      name: 'Ardit',
      onboardingComplete: true,
      sex: 'male',
      age: 25,
      heightCm: 178,
      weightKg: 80,
    ),
  );
  if (withBench) {
    state.workoutLogs = <WorkoutLog>[
      WorkoutLog(
        id: 'w1',
        date: '2026-12-01',
        dayId: 'push',
        dayTitle: 'Push Day',
        exercises: const <Exercise>[
          Exercise(
            id: 'e1',
            name: 'Barbell Bench Press',
            sets: 3,
            reps: '5',
            weight: 100,
            unit: 'kg',
          ),
        ],
      ),
    ];
  }
  return state;
}

Future<void> _openRanks(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('nav-ranks')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The Ranks page embeds the exercise library. Load it once outside the fake
  // async zone, or the first sheet that awaits it never completes.
  setUpAll(() => ExerciseCatalog.load());

  testWidgets('the ranks tab sits after Train and shows the chest rank', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const ValueKey<String>('nav-ranks')), findsOneWidget);
    await _openRanks(tester);

    expect(find.text('Your rank'), findsOneWidget);
    expect(find.text('OVERALL RANK'), findsOneWidget);
    expect(find.text('CHEST'), findsOneWidget);
    expect(find.text('PROFICIENT II'), findsWidgets);
    expect(find.text('Bench Press'), findsWidgets);
    expect(
      find.byKey(const ValueKey<String>('strength-share')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping a muscle opens its rank panel', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    final Finder tile = find.byKey(
      const ValueKey<String>('strength-muscle-chest'),
    );
    await tester.ensureVisible(tile);
    await tester.pump();
    await tester.tap(tile);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('BENCH PRESS STANDARD'), findsOneWidget);
    expect(find.text('FOR PROFICIENT I'), findsOneWidget);
    expect(find.text('BEST LIFT'), findsOneWidget);
    expect(find.text('HISTORY'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('muscle-add-lift')),
      findsOneWidget,
    );
  });

  testWidgets('an empty profile and empty history still render', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 620);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state(withBench: false);
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    expect(find.text('Untrained III'), findsWidgets);
    expect(find.text('NO SET YET'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a PR is saved for the exercise the user picks', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state(withBench: false);
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    final Finder add = find.byKey(const ValueKey<String>('strength-add-lift'));
    await tester.ensureVisible(add);
    await tester.pump();
    await tester.tap(add);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // The picker groups every exercise of the library.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('pr-search')),
        matching: find.byType(TextField),
      ),
      'dumbbell bench',
    );
    await tester.pump();
    await tester.tap(find.text('Dumbbell Bench Press'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('log-lift-weight')),
        matching: find.byType(TextField),
      ),
      '40',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('log-lift-reps')),
        matching: find.byType(TextField),
      ),
      '12',
    );
    await tester.pump();
    final Finder save = find.byKey(const ValueKey<String>('log-lift-save'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(state.manualLifts, hasLength(1));
    expect(state.manualLifts.single.exerciseName, 'Dumbbell Bench Press');
    expect(state.manualLifts.single.muscleId, 'chest');
    expect(state.manualLifts.single.liftId, '');
    expect(state.manualLifts.single.weightKg, 40);
    // 12 reps is a valid PR. The old input rejected every value above 10.
    expect(state.manualLifts.single.reps, 12);
  });

  testWidgets('the PR sheet searches the library', (WidgetTester tester) async {
    final AppState state = await _state(withBench: false);
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    final Finder add = find.byKey(const ValueKey<String>('strength-add-lift'));
    await tester.ensureVisible(add);
    await tester.pump();
    await tester.tap(add);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final Finder field = find.descendant(
      of: find.byKey(const ValueKey<String>('pr-search')),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, 'dumbbell bench');
    await tester.pump();

    expect(find.text('Dumbbell Bench Press'), findsOneWidget);
    expect(find.text('Barbell Bench Press'), findsNothing);

    await tester.enterText(field, '');
    await tester.pump();
    expect(find.text('Barbell Bench Press'), findsOneWidget);
  });

  testWidgets('the panel adds a PR for the muscle', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state(withBench: false);
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    final Finder tile = find.byKey(
      const ValueKey<String>('strength-muscle-chest'),
    );
    await tester.ensureVisible(tile);
    await tester.pump();
    await tester.tap(tile);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // The footer speaks for the muscle, not for one lift.
    expect(find.text('ADD A PR FOR THE CHEST'), findsOneWidget);
    final Finder addPr = find.byKey(const ValueKey<String>('muscle-add-lift'));
    await tester.ensureVisible(addPr);
    await tester.tap(addPr);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('THIS PR SETS YOUR CHEST RANK.'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('log-lift-weight')),
        matching: find.byType(TextField),
      ),
      '110',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('log-lift-reps')),
        matching: find.byType(TextField),
      ),
      '5',
    );
    await tester.pump();
    final Finder save = find.byKey(const ValueKey<String>('log-lift-save'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(state.manualLifts, hasLength(1));
    expect(state.manualLifts.single.liftId, 'bench_press');
    expect(state.manualLifts.single.muscleId, 'chest');
    expect(state.manualLifts.single.exerciseName, 'Bench Press');
    expect(find.text('PROFICIENT I'), findsWidgets);
  });

  testWidgets('the panel lists exercises for its muscle', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(withBench: false);
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    final Finder tile = find.byKey(
      const ValueKey<String>('strength-muscle-chest'),
    );
    await tester.ensureVisible(tile);
    await tester.pump();
    await tester.tap(tile);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.byKey(const ValueKey<String>('muscle-exercises-chest')),
      findsOneWidget,
    );
    expect(find.text('Barbell Bench Press'), findsWidgets);
  });

  testWidgets('the rank guide explains every tier', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    final Finder guide = find.byKey(
      const ValueKey<String>('strength-rank-guide'),
    );
    await tester.ensureVisible(guide);
    await tester.pump();
    await tester.tap(guide);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('WHAT RANKS MEAN'), findsOneWidget);
    expect(find.text('THE INDEX'), findsOneWidget);
    expect(find.text('INDEX 100–130'), findsOneWidget);
    expect(find.text('INDEX 250+'), findsOneWidget);
    expect(find.text('OLYMPIAN'), findsWidgets);
    // Each tier row leads with the medal, not its index number.
    expect(
      find.byKey(const ValueKey<String>('guide-medal-proficient')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('guide-medal-olympian')),
      findsOneWidget,
    );
  });

  testWidgets('crossing a tier plays one rank-up banner', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(withBench: false);
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    // One Proficient lift per muscle pushes the overall average to 100.
    state.workoutLogs = <WorkoutLog>[
      WorkoutLog(
        id: 'w9',
        date: '2026-12-02',
        dayId: 'full',
        dayTitle: 'Full Body',
        exercises: <Exercise>[
          for (final LiftStandard lift in kLiftStandards)
            Exercise(
              id: lift.id,
              name: lift.aliases.first,
              sets: 1,
              reps: '5',
              weight: lift.maleProficientKg,
              unit: 'kg',
            ),
        ],
      ),
    ];
    state.setSplit(state.workoutSplit);
    await tester.pump();
    // The controller starts in a post-frame callback, so the first tick lands
    // on the next frame and the banner paints on the one after it.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('PROFICIENT II'), findsWidgets);
    expect(find.text('NEW RANK'), findsOneWidget);
    expect(find.text('OVERALL'), findsOneWidget);
    // The award is the medal for the tier that was reached.
    expect(
      find.byKey(const ValueKey<String>('medal-reveal-medal')),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 1900));
    expect(find.byKey(const ValueKey<String>('medal-reveal')), findsNothing);
  });

  testWidgets('the tier ladder shows one medal per tier', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    for (final StrengthTier tier in kStrengthTiers) {
      expect(
        find.byKey(ValueKey<String>('tier-medal-${tier.id}')),
        findsOneWidget,
        reason: tier.id,
      );
    }
  });

  testWidgets('changing weight in Settings recomputes every rank', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    expect(find.text('117'), findsWidgets);
    state.saveSettings(state.settings.copyWith(weightKg: 95));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // A heavier frame has more capacity, so the same bench press scores lower.
    expect(find.text('117'), findsNothing);
    expect(find.text('109'), findsWidgets);
  });

  testWidgets('a broken profile shows the prompt and links to Settings', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(withBench: false);
    state.saveSettings(state.settings.copyWith(age: 0, heightCm: 0));
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    expect(
      find.byKey(const ValueKey<String>('strength-profile-prompt')),
      findsOneWidget,
    );
    expect(find.text('Rank locked'), findsOneWidget);
    expect(find.text('LOCKED'), findsWidgets);

    final Finder open = find.byKey(
      const ValueKey<String>('strength-profile-open'),
    );
    await tester.ensureVisible(open);
    await tester.pump();
    await tester.tap(open);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.byKey(const ValueKey<String>('settings-units')),
      findsOneWidget,
    );
  });

  testWidgets(
    'a muscle rank-up raises the banner even when the overall stays put',
    (WidgetTester tester) async {
      final AppState state = await _state();
      await tester.pumpWidget(GymFiApp(state: state));
      await tester.pump(const Duration(milliseconds: 300));
      await _openRanks(tester);

      state.addManualLift(
        ManualLift(
          id: 'bench-2',
          liftId: 'bench_press',
          weightKg: 130,
          reps: 5,
          date: '2026-12-10',
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('NEW RANK'), findsOneWidget);
      expect(find.text('ADVANCED II'), findsWidgets);
      expect(find.text('CHEST'), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('medal-reveal-medal')),
        findsOneWidget,
      );
    },
  );

  testWidgets('the share sheet opens on the rank card', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    await tester.tap(find.byKey(const ValueKey<String>('strength-share')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('STRENGTH RANK'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('share-save')), findsOneWidget);
  });

  testWidgets('the stage keeps more than half the screen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    final Size stage = tester.getSize(
      find.byKey(const ValueKey<String>('strength-stage')),
    );
    expect(stage.height, greaterThanOrEqualTo(932 / 2));
  });

  testWidgets('front and back show together', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    expect(
      tester.widget<RankBodyMap>(find.byType(RankBodyMap)).view,
      BodyView.both,
    );
    expect(
      find.byKey(const ValueKey<String>('strength-label-front')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('strength-label-back')),
      findsOneWidget,
    );
    // No switch to find: both halves are on screen at once.
    expect(
      find.byKey(const ValueKey<String>('strength-view-back')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('strength-view-front')),
      findsNothing,
    );
  });

  testWidgets('tapping the body opens the matching muscle', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    final Rect body = tester.getRect(find.byType(RankBodyMap));
    // Centre of the left chest region in the 535 x 462 front-and-back view.
    await tester.tapAt(
      body.topLeft + Offset(body.width * 114 / 535, body.height * 105 / 462),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('BENCH PRESS STANDARD'), findsOneWidget);
  });

  testWidgets('every muscle carries its own rank', (WidgetTester tester) async {
    final AppState state = await _state();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    expect(find.byType(MuscleGlyph), findsNWidgets(kRankedMuscleIds.length));
    for (final String id in kRankedMuscleIds) {
      expect(
        find.byKey(ValueKey<String>('strength-muscle-$id')),
        findsOneWidget,
      );
    }
    // The chest tile reads its own rank, not only the overall one.
    expect(find.text('PROFICIENT II'), findsOneWidget);

    // The mark is a whole body, not a square crop of one muscle.
    final Size mark = tester.getSize(find.byType(MuscleGlyph).first);
    expect(mark.height / mark.width, closeTo(462 / (535 / 2), 0.05));
  });

  testWidgets('calves carry a rank and the add strip closes the grid', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state(withBench: false);
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    expect(kRankedMuscleIds, contains('calves'));
    expect(
      find.byKey(const ValueKey<String>('strength-muscle-calves')),
      findsOneWidget,
    );
    expect(find.text('CALVES'), findsOneWidget);
    expect(find.text('Standing Calf Raise'), findsOneWidget);

    final Finder strip = find.byKey(
      const ValueKey<String>('strength-add-lift'),
    );
    await tester.ensureVisible(strip);
    await tester.pump();
    final Size stripSize = tester.getSize(strip);
    final Size tileSize = tester.getSize(
      find.byKey(const ValueKey<String>('strength-muscle-chest')),
    );
    // Two columns wide, and a thin band rather than a full tile.
    expect(stripSize.width, closeTo(tileSize.width * 2 + 10, 1));
    expect(stripSize.height, lessThan(tileSize.height * 0.6));
  });

  testWidgets('every region of the body map carries its rank colour', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    state.workoutLogs = <WorkoutLog>[
      ...state.workoutLogs,
      WorkoutLog(
        id: 'w2',
        date: '2026-12-02',
        dayId: 'pull',
        dayTitle: 'Pull Day',
        exercises: const <Exercise>[
          Exercise(
            id: 'e2',
            name: 'Barbell Row',
            sets: 3,
            reps: '5',
            weight: 90,
            unit: 'kg',
          ),
          Exercise(
            id: 'e3',
            name: 'Cable Crunch',
            sets: 3,
            reps: '10',
            weight: 60,
            unit: 'kg',
          ),
        ],
      ),
    ];
    final StrengthReport report = buildStrengthReport(
      profile: strengthProfileFrom(state.settings),
      logs: state.workoutLogs,
      manualLifts: state.manualLifts,
    );
    final Map<String, Color> colors = rankMapColors(report);
    // The back is one rank: lats, lower back and traps share one colour.
    expect(colors['lowerback'], colors['back']);
    expect(colors['trapezius'], colors['back']);
    // The abs are one rank: the obliques take the abs colour.
    expect(colors['obliques'], colors['abdomen']);
    // The forearms are ranked, so they take a colour too.
    expect(colors['forearm'], isNotNull);
    // Every painted region is covered; none stays neutral.
    expect(
      colors.keys,
      containsAll(<String>[
        'biceps',
        'forearm',
        'chest',
        'triceps',
        'abdomen',
        'obliques',
        'quads',
        'shoulders',
        'calves',
        'trapezius',
        'back',
        'lowerback',
        'hamstrings',
        'glutes',
      ]),
    );
  });

  testWidgets('the back and abs marks cover their whole region', (
    WidgetTester tester,
  ) async {
    // The back includes the lower back and the traps.
    expect(
      rankGroupIds('back'),
      containsAll(<String>['back', 'lowerback', 'trapezius']),
    );
    // The abs include the obliques.
    expect(
      rankGroupIds('abdomen'),
      containsAll(<String>['abdomen', 'obliques']),
    );
    // Taps on those regions open the ranked muscle that owns them.
    expect(rankedRegionOwner('lowerback'), 'back');
    expect(rankedRegionOwner('trapezius'), 'back');
    expect(rankedRegionOwner('obliques'), 'abdomen');
    expect(rankedRegionOwner('chest'), 'chest');
  });

  testWidgets('the lift list is merged into the muscle tiles', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    expect(find.text('YOUR LIFTS'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('strength-add-lift')),
      findsOneWidget,
    );
    // Each tile carries the lift behind its rank.
    expect(find.text('Bench Press'), findsOneWidget);
  });

  testWidgets(
    'a 55 kg x 8 log updates, survives leaving, and survives a cold start',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final AppState state = await _state(withBench: false);
      state.workoutLogs = <WorkoutLog>[
        WorkoutLog(
          id: 'w55',
          date: '2026-12-13',
          dayId: 'push',
          dayTitle: 'Push Day',
          exercises: const <Exercise>[
            Exercise(
              id: 'e55',
              name: 'Barbell Bench Press',
              sets: 1,
              reps: '8',
              weight: 55,
              unit: 'kg',
            ),
          ],
        ),
      ];
      await tester.pumpWidget(GymFiApp(state: state));
      await tester.pump(const Duration(milliseconds: 300));
      await _openRanks(tester);

      expect(find.text('55 kg × 8'), findsWidgets);

      // A stronger set in the same session moves the rank without a restart.
      state.logWorkoutOn(
        const WorkoutDay(
          id: 'push',
          title: 'Push Day',
          exercises: <Exercise>[
            Exercise(
              id: 'e80',
              name: 'Barbell Bench Press',
              sets: 1,
              reps: '5',
              weight: 80,
              unit: 'kg',
            ),
          ],
        ),
        '2026-12-14',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('80 kg × 5'), findsWidgets);
      expect(find.text('55 kg × 8'), findsNothing);

      // Leave Ranks and come back.
      await tester.tap(find.byKey(const ValueKey<String>('nav-train')));
      await tester.pump(const Duration(milliseconds: 400));
      await _openRanks(tester);
      expect(find.text('80 kg × 5'), findsWidgets);

      // Cold start: read the saved vault into a fresh AppState.
      await state.persistNow();
      final AppState cold = await AppState.bootstrap();
      await tester.pumpWidget(GymFiApp(state: cold));
      await tester.pump(const Duration(milliseconds: 300));
      await _openRanks(tester);
      expect(find.text('80 kg × 5'), findsWidgets);
      expect(find.text('55 kg × 8'), findsNothing);
    },
  );

  testWidgets('the muscle panel explains the tier and lists its PRs', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    state.addManualLift(
      ManualLift(
        id: 'bench-pr',
        liftId: 'bench_press',
        weightKg: 100,
        reps: 4,
        date: '2026-12-08',
      ),
    );
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    final Finder tile = find.byKey(
      const ValueKey<String>('strength-muscle-chest'),
    );
    await tester.ensureVisible(tile);
    await tester.pump();
    await tester.tap(tile);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('WHAT PROFICIENT MEANS'), findsOneWidget);
    expect(find.textContaining('1.5 to 3 years'), findsOneWidget);
    // The panel leads with the medal this body part has earned.
    expect(find.byKey(const ValueKey<String>('muscle-medal')), findsOneWidget);
    expect(find.text('PRS YOU ADDED'), findsOneWidget);
    expect(find.text('100 kg × 4'), findsOneWidget);
  });

  testWidgets('a hand-added PR can be removed and stays removed', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    state.addManualLift(
      const ManualLift(
        id: 'chest-pr-remove',
        liftId: 'bench_press',
        weightKg: 130,
        reps: 5,
        date: '2026-12-10',
      ),
    );
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await _openRanks(tester);

    final Finder tile = find.byKey(
      const ValueKey<String>('strength-muscle-chest'),
    );
    await tester.ensureVisible(tile);
    await tester.pump();
    await tester.tap(tile);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('130 kg × 5'), findsWidgets);
    final Finder remove = find.byKey(
      const ValueKey<String>('pr-delete-chest-pr-remove'),
    );
    expect(remove, findsOneWidget);
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('REMOVE THIS PR?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('confirm-sheet-ok')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(state.manualLifts, isEmpty);
    expect(find.text('130 kg × 5'), findsNothing);
    // The best training set becomes the lift again.
    expect(find.text('100 kg × 5'), findsWidgets);

    // The delete is written at once, so a cold start cannot bring it back.
    await state.persistNow();
    final AppState cold = await AppState.bootstrap();
    expect(cold.manualLifts, isEmpty);
  });
}
