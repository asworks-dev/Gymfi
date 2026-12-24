// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/models/progress_photo.dart';
import 'package:gymfi_flutter/models/weight_entry.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/theme/app_theme.dart';
import 'package:gymfi_flutter/util/dates.dart';
import 'package:gymfi_flutter/util/units.dart';
import 'package:gymfi_flutter/widgets/progress_photo_image.dart';
import 'package:gymfi_flutter/widgets/progress_share_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A valid 1 x 1 PNG, so the image decodes in the test instead of failing.
const String _tinyPng =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

Future<AppState> _state({
  String goal = 'lose',
  bool withPhotos = true,
  bool withWeights = true,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppState state = await AppState.bootstrap();
  state.saveSettings(
    state.settings.copyWith(
      name: 'Ardit',
      goal: goal,
      unitSystem: 'kg',
      onboardingComplete: true,
    ),
  );
  if (withWeights) {
    state.addWeightForDate('2026-10-01', 80, 'kg');
    state.addWeightForDate('2026-11-02', 78, 'kg');
    state.addWeightForDate('2026-12-11', 76, 'kg');
  }
  if (withPhotos) {
    state.progressPhotos = <ProgressPhoto>[
      const ProgressPhoto(
        id: 'p1',
        date: '2026-10-01',
        imageUrl: _tinyPng,
        note: 'First striations',
      ),
      const ProgressPhoto(id: 'p2', date: '2026-11-02', imageUrl: _tinyPng),
      const ProgressPhoto(
        id: 'p3',
        date: '2026-12-11',
        imageUrl: _tinyPng,
        note: 'Shoulders fuller',
      ),
    ];
  }
  return state;
}

Future<void> _openStats(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(430, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(GymFiApp(state: state));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.byKey(const ValueKey<String>('nav-stats')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// The app keeps a ticker alive on every page, so `pumpAndSettle` never
/// returns here; the rest of the suite pumps fixed durations for the same
/// reason. Two frames advance the transition and remove the old route.
Future<void> _settle(WidgetTester tester, [int milliseconds = 500]) async {
  await tester.pump();
  await tester.pump(Duration(milliseconds: milliseconds));
  await tester.pump();
}

Future<void> _openGallery(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('open-progress-gallery')));
  await _settle(tester);
}

void main() {
  testWidgets('the stats page leads with the goal card', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openStats(tester, state);

    expect(find.text('YOUR GOAL'), findsOneWidget);
    expect(find.text('Lose fat'), findsOneWidget);
    expect(find.text('CHANGE'), findsOneWidget);
    expect(find.text('WEIGHT TREND'), findsOneWidget);
    expect(find.text('Add progress photo'), findsOneWidget);
    expect(find.text('Progress'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the goal card counts from the first weigh-in', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openStats(tester, state);

    expect(find.text('LOST SINCE OCT 01'), findsOneWidget);
    expect(find.text('−4 kg'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('goal-change')));
    await _settle(tester);
    await tester.tap(find.text('Build muscle'));
    await _settle(tester);

    expect(state.settings.goal, 'build');
    // The new phase has no weigh-in of its own, so it starts at zero and the
    // last line carries the whole journey instead.
    expect(find.text('GAINED SINCE OCT 01'), findsNothing);
    expect(find.text('NO WEIGH-INS IN THIS PHASE YET'), findsOneWidget);
    expect(find.textContaining('PHASE 2 OF 2'), findsOneWidget);
    expect(find.text('ALL TIME −4 kg'), findsOneWidget);
  });

  testWidgets('the photo strip starts on the newest photo', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openStats(tester, state);

    expect(find.text('DEC 11, 2026'), findsOneWidget);
    final Offset newest = tester.getTopLeft(
      find.byKey(const ValueKey<String>('photo-tile-p3')),
    );
    final Offset older = tester.getTopLeft(
      find.byKey(const ValueKey<String>('photo-tile-p2')),
    );
    expect(newest.dx, lessThan(older.dx));

    final ScrollableState strip = tester.state<ScrollableState>(
      find.descendant(
        of: find.byKey(const ValueKey<String>('photo-strip')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(strip.position.pixels, 0);
  });

  testWidgets('a typed date filters the strip', (WidgetTester tester) async {
    final AppState state = await _state();
    await _openStats(tester, state);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('photo-search')),
        matching: find.byType(TextField),
      ),
      'dec',
    );
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('photo-tile-p3')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('photo-tile-p2')), findsNothing);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('photo-search')),
        matching: find.byType(TextField),
      ),
      'jan',
    );
    await tester.pump();
    expect(find.text('NO PHOTOS ON THAT DATE'), findsOneWidget);
  });

  testWidgets('the photo section collapses and hides its controls', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openStats(tester, state);

    expect(find.byKey(const ValueKey<String>('photo-strip')), findsOneWidget);
    expect(find.text('Add progress photo'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('open-progress-gallery')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('photo-section-toggle')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byKey(const ValueKey<String>('photo-strip')), findsNothing);
    expect(find.byKey(const ValueKey<String>('photo-search')), findsNothing);
    expect(find.text('Add progress photo'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('open-progress-gallery')),
      findsNothing,
    );
    expect(find.text('WEIGHT TREND'), findsOneWidget);
    expect(state.settings.photosCollapsed, isTrue);

    await tester.tap(
      find.byKey(const ValueKey<String>('photo-section-toggle')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byKey(const ValueKey<String>('photo-strip')), findsOneWidget);
    expect(state.settings.photosCollapsed, isFalse);
  });

  testWidgets('the collapsed photo section survives a reload', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openStats(tester, state);
    await tester.tap(
      find.byKey(const ValueKey<String>('photo-section-toggle')),
    );
    await tester.pump();
    await state.persistNow();

    final AppState reloaded = await AppState.bootstrap();
    expect(reloaded.settings.photosCollapsed, isTrue);
  });

  testWidgets('progress photos draw without an inset fill', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openStats(tester, state);

    expect(find.byType(ProgressPhotoImage), findsWidgets);
    expect(
      find.descendant(
        of: find.byType(ProgressPhotoImage).first,
        matching: find.byType(ColoredBox),
      ),
      findsNothing,
    );
  });

  testWidgets('gallery tiles fill their square', (WidgetTester tester) async {
    final AppState state = await _state();
    await _openStats(tester, state);
    await _openGallery(tester);

    final Image image = tester.widget<Image>(
      find.descendant(
        of: find.byKey(const ValueKey<String>('gallery-tile-p3')),
        matching: find.byType(Image),
      ),
    );
    expect(image.fit, BoxFit.cover);
  });

  testWidgets('the gallery groups photos by month', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openStats(tester, state);
    await _openGallery(tester);

    expect(find.text('Progress Gallery'), findsOneWidget);
    expect(find.text('DECEMBER 2026'), findsOneWidget);
    expect(find.text('NOVEMBER 2026'), findsOneWidget);
    expect(find.text('OCTOBER 2026'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('gallery-tile-p3')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the album moves between photos', (WidgetTester tester) async {
    final AppState state = await _state();
    await _openStats(tester, state);
    await _openGallery(tester);

    await tester.tap(find.byKey(const ValueKey<String>('gallery-tile-p3')));
    await _settle(tester);
    expect(find.text('Fri, Dec 11, 2026'), findsOneWidget);
    expect(find.text('1 OF 3'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('photo-next')));
    await _settle(tester);
    expect(find.text('Mon, Nov 2, 2026'), findsOneWidget);
    expect(find.text('2 OF 3'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('photo-prev')));
    await _settle(tester);
    expect(find.text('1 OF 3'), findsOneWidget);
  });

  testWidgets('a note is written on the photo and read back', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openStats(tester, state);
    await _openGallery(tester);
    await tester.tap(find.byKey(const ValueKey<String>('gallery-tile-p3')));
    await _settle(tester);

    await tester.enterText(
      find.byKey(const ValueKey<String>('photo-note-input')),
      'Felt lean today',
    );
    await tester.tap(find.byKey(const ValueKey<String>('photo-note-save')));
    await tester.pump(const Duration(milliseconds: 400));

    final ProgressPhoto saved = state.progressPhotos.firstWhere(
      (ProgressPhoto photo) => photo.id == 'p3',
    );
    expect(saved.note, 'Felt lean today');
    // Saving closes the card so it does not sit over the photo.
    expect(find.byKey(const ValueKey<String>('photo-note-card')), findsNothing);

    // The note opens again only from the Note pill.
    await tester.tap(find.byKey(const ValueKey<String>('photo-note-pill')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const ValueKey<String>('photo-note-card')),
      findsOneWidget,
    );
    expect(find.text('Felt lean today'), findsWidgets);

    // Let the snackbar timer run out before the test ends.
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('removing a photo returns to the gallery', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openStats(tester, state);
    await _openGallery(tester);
    await tester.tap(find.byKey(const ValueKey<String>('gallery-tile-p3')));
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey<String>('photo-delete')));
    await _settle(tester);
    await tester.tap(find.text('REMOVE PHOTO'));
    await _settle(tester, 800);

    expect(find.text('Progress Gallery'), findsOneWidget);
    expect(state.progressPhotos.length, 2);
    expect(find.byKey(const ValueKey<String>('gallery-tile-p3')), findsNothing);
  });

  testWidgets('the weight trend opens the tapped point', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openStats(tester, state);

    await tester.tap(find.byKey(const ValueKey<String>('trend-point-0')));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('OCT 01'), findsOneWidget);
    expect(find.text('80 kg'), findsOneWidget);
  });

  testWidgets('a weight logged under the trend lands on the chart', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openStats(tester, state);

    await tester.enterText(
      find.byKey(const ValueKey<String>('weight-field')),
      '75',
    );
    await tester.tap(find.byKey(const ValueKey<String>('weight-add')));
    await tester.pump(const Duration(milliseconds: 400));

    final String today = dateKeyOf(DateTime.now());
    final WeightEntry? entry = state.weightForDateKey(today);
    expect(entry, isNotNull);
    expect(fromKg(entry!.weight, 'kg'), closeTo(75, 0.01));

    final TextField field = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const ValueKey<String>('weight-field')),
        matching: find.byType(TextField),
      ),
    );
    expect(field.controller!.text, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a second weigh-in the same day replaces the first', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(withWeights: false);
    await _openStats(tester, state);

    for (final String value in <String>['80', '79']) {
      await tester.enterText(
        find.byKey(const ValueKey<String>('weight-field')),
        value,
      );
      await tester.tap(find.byKey(const ValueKey<String>('weight-add')));
      await tester.pump(const Duration(milliseconds: 400));
    }

    final String today = dateKeyOf(DateTime.now());
    final List<WeightEntry> todays = state.weightEntries
        .where((WeightEntry entry) => entry.date == today)
        .toList(growable: false);
    expect(todays, hasLength(1));
    expect(fromKg(todays.single.weight, 'kg'), closeTo(79, 0.01));
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('the keyboard done key adds the weight', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(withWeights: false);
    await _openStats(tester, state);

    await tester.enterText(
      find.byKey(const ValueKey<String>('weight-field')),
      '77',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 400));

    final WeightEntry? entry = state.weightForDateKey(
      dateKeyOf(DateTime.now()),
    );
    expect(entry, isNotNull);
    expect(fromKg(entry!.weight, 'kg'), closeTo(77, 0.01));

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('the goal card lists Recomposition and saves the pick', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openStats(tester, state);

    await tester.tap(find.byKey(const ValueKey<String>('goal-change')));
    await _settle(tester);
    expect(find.text('Recomposition'), findsOneWidget);

    await tester.tap(find.text('Recomposition'));
    await _settle(tester);
    expect(state.settings.goal, 'recomp');
    expect(find.text('Recomposition'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the header share button opens the progress share sheet', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openStats(tester, state);

    await tester.tap(find.byKey(const ValueKey<String>('share-progress')));
    await _settle(tester);

    expect(find.text('SHARE PROGRESS'), findsOneWidget);
    expect(find.text('SAVE PNG'), findsOneWidget);
    expect(find.text('TREND + PHOTOS'), findsOneWidget);
    expect(find.text('CHOOSE'), findsNothing);
    expect(find.byType(ProgressShareCard), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('share-mode-photos')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ProgressShareCard), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('share-photo-pick-0')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('the photos mode swaps a photo from the app gallery', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openStats(tester, state);

    await tester.tap(find.byKey(const ValueKey<String>('share-progress')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('share-mode-photos')));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey<String>('share-photo-pick-0')));
    await _settle(tester);
    expect(find.text('Pick a photo'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('gallery-tile-p2')));
    await _settle(tester);
    expect(find.text('SHARE PROGRESS'), findsOneWidget);
    expect(find.byType(ProgressShareCard), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('the share card states the trend in the chosen unit', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppColors.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProgressShareCard(
              weights: state.weightsOldestFirst,
              unit: 'kg',
              goal: 'lose',
              settings: state.settings,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('WEIGHT TREND'), findsOneWidget);
    expect(find.text('−4 kg'), findsOneWidget);
    expect(find.text('LOST SINCE OCT 01'), findsOneWidget);
    expect(find.text('WEIGH-INS'), findsOneWidget);
    // The footer is the handle plus the badge, never the display name.
    expect(find.text('@ardit'), findsOneWidget);
    expect(find.text('Ardit'), findsNothing);
    expect(find.text('ARDIT'), findsNothing);
    expect(find.text('MADE WITH '), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Let the state's debounced save timer fire before the test ends.
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('the trend marks where a new phase starts', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    state.changeGoal('build', at: DateTime(2026, 12, 1));
    await _openStats(tester, state);

    // Dec 11 is the third weigh-in and the first one under the new goal.
    expect(
      find.byKey(const ValueKey<String>('trend-phase-2')),
      findsOneWidget,
    );
    expect(find.text('BULK'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the share sheet shares one completed phase', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    state.changeGoal('build', at: DateTime(2026, 12, 1));
    await _openStats(tester, state);

    await tester.tap(find.byKey(const ValueKey<String>('share-progress')));
    await _settle(tester);

    // The current phase is the default, and it holds one weigh-in.
    final Finder card = find.byType(ProgressShareCard);
    expect(
      find.descendant(of: card, matching: find.text('BULK · DEC 11')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('0 kg')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey<String>('share-range-0')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.descendant(
        of: card,
        matching: find.text('CUT · OCT 1 – NOV 2, 2026'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('−2 kg')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('LOST SINCE OCT 01')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('an empty vault shows the first-photo state', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(withPhotos: false, withWeights: false);
    await _openStats(tester, state);

    expect(find.text('NO PHOTOS YET'), findsOneWidget);
    expect(find.text('LOG YOUR FIRST WEIGH-IN'), findsOneWidget);
    expect(find.text('No weigh-ins yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
