// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/config/keys.dart';
import 'package:gymfi_flutter/models/food_keys.dart';
import 'package:gymfi_flutter/models/user_settings.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/strength/profile_adapter.dart';
import 'package:gymfi_flutter/strength/ranking.dart';
import 'package:gymfi_flutter/util/dates.dart';
import 'package:gymfi_flutter/util/profile_photo.dart';
import 'package:gymfi_flutter/util/units.dart';
import 'package:gymfi_flutter/widgets/settings_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A real 1x1 PNG as the app stores it: a JPEG data URL is decoded by bytes.
const String _photo =
    'data:image/jpeg;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppState state = await AppState.bootstrap();
  state.saveSettings(
    state.settings.copyWith(
      name: 'Ardit',
      onboardingComplete: true,
      unitSystem: 'kg',
      badge: 'blue',
    ),
  );
  state.workoutLogs = <WorkoutLog>[
    const WorkoutLog(
      id: 'l1',
      date: '2026-12-08',
      dayId: 'd1',
      dayTitle: 'Upper',
      exercises: <Exercise>[
        Exercise(
          id: 'e1',
          name: 'Bench Press',
          sets: 3,
          reps: '10',
          weight: 50,
          unit: 'kg',
        ),
      ],
    ),
    const WorkoutLog(
      id: 'l2',
      date: '2026-12-09',
      dayId: 'd2',
      dayTitle: 'Lower',
      exercises: <Exercise>[
        Exercise(
          id: 'e2',
          name: 'Squat',
          sets: 3,
          reps: '10',
          weight: 60,
          unit: 'kg',
        ),
      ],
    ),
  ];
  // Today, not a fixed date: the save below must replace it, and a fixed
  // date stops matching as soon as the calendar moves.
  state.addWeightForDate(dateKeyOf(DateTime.now()), 76, 'kg');
  return state;
}

Future<void> _openSettings(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(430, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(GymFiApp(state: state));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.byTooltip('Settings'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _field(String key) => find.descendant(
  of: find.byKey(ValueKey<String>(key)),
  matching: find.byType(TextField),
);

String _fieldText(WidgetTester tester, String key) =>
    tester.widget<TextField>(_field(key)).controller!.text;

Future<void> _enter(WidgetTester tester, String key, String text) async {
  final Finder field = _field(key);
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pump();
}

Finder _inPill(String key, String text) => find.descendant(
  of: find.byKey(ValueKey<String>(key)),
  matching: find.text(text),
);

void main() {
  testWidgets(
    'the profile hero shows the name, handle, badge and lifetime stats',
    (WidgetTester tester) async {
      final AppState state = await _state();
      await _openSettings(tester, state);

      expect(find.text('Ardit'), findsOneWidget);
      expect(find.text('@ardit'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('profile-badge')),
        findsOneWidget,
      );

      // Two sessions and 1500 + 1800 kg; the rank replaces the estimated time
      // and must match the engine the Ranks page uses.
      final StrengthReport ranking = buildStrengthReport(
        profile: strengthProfileFrom(state.settings),
        logs: state.workoutLogs,
        manualLifts: state.manualLifts,
      );
      expect(_inPill('profile-stat-workouts', '2'), findsOneWidget);
      expect(_inPill('profile-stat-rank', 'RANK'), findsOneWidget);
      expect(
        _inPill('profile-stat-rank', ranking.overall.tier.label),
        findsOneWidget,
      );
      expect(_inPill('profile-stat-lifted', '3.3k kg'), findsOneWidget);

      expect(_inPill('profile-stat-weight', '76 kg'), findsOneWidget);
    },
  );

  testWidgets(
    'the settings page uses independent strips and no duplicate rows',
    (WidgetTester tester) async {
      final AppState state = await _state();
      await _openSettings(tester, state);

      for (final String key in <String>[
        'settings-units',
        'settings-goal',
        'settings-daily-fuel',
        'settings-theme',
        'settings-progress',
        'settings-share-progress',
        'settings-share-cards',
        'settings-history',
        'settings-report',
        'settings-api-keys',
        'settings-data',
      ]) {
        expect(find.byKey(ValueKey<String>(key)), findsOneWidget);
      }
      expect(find.text('CHANGE COVER'), findsNothing);
      expect(find.text('Training days'), findsNothing);
      expect(find.text('Daily calories'), findsNothing);
      expect(find.text('Daily protein'), findsNothing);
      expect(find.text('Use suggested targets'), findsNothing);
      expect(find.text('PROFILE'), findsNothing);
      expect(find.text('Daily calories & protein'), findsOneWidget);
    },
  );

  testWidgets('the profile hero keeps the exact name case', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    state.saveSettings(
      state.settings.copyWith(name: 'ArDit', handle: 'ArDit.HQ'),
    );
    await _openSettings(tester, state);

    // The name is shown as typed; it is data, not a label.
    expect(find.text('ArDit'), findsOneWidget);
    expect(find.text('ARDIT'), findsNothing);
    expect(find.text('@ArDit.HQ'), findsOneWidget);
  });

  testWidgets('the share progress strip opens the progress share sheet', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openSettings(tester, state);

    final Finder strip = find.byKey(
      const ValueKey<String>('settings-share-progress'),
    );
    await tester.ensureVisible(strip);
    await tester.tap(strip);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('SHARE PROGRESS'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('share-mode-photos')),
      findsOneWidget,
    );
  });

  testWidgets('API keys and Data sit under their own section', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openSettings(tester, state);

    final Finder label = find.text('DATA & KEYS');
    expect(label, findsOneWidget);
    final double reportY = tester
        .getTopLeft(find.byKey(const ValueKey<String>('settings-report')))
        .dy;
    final double labelY = tester.getTopLeft(label).dy;
    final double keysY = tester
        .getTopLeft(find.byKey(const ValueKey<String>('settings-api-keys')))
        .dy;
    final double dataY = tester
        .getTopLeft(find.byKey(const ValueKey<String>('settings-data')))
        .dy;

    // The label closes the progress section and opens the keys section.
    expect(reportY < labelY, isTrue);
    expect(labelY < keysY, isTrue);
    expect(keysY < dataY, isTrue);
  });

  testWidgets('edit profile prefills the identity and saves fuel', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    state.saveSettings(state.settings.copyWith(photo: _photo));
    await _openSettings(tester, state);

    await tester.tap(find.byKey(const ValueKey<String>('edit-profile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // The sheet opens with the photo chosen at setup, not an empty picker.
    final SettingsAvatar sheetAvatar = tester.widget<SettingsAvatar>(
      find.byType(SettingsAvatar).last,
    );
    expect(sheetAvatar.image, decodeProfilePhoto(_photo));

    // The username field takes the name-based username from setup.
    expect(_fieldText(tester, 'edit-name-field'), 'Ardit');
    expect(_fieldText(tester, 'edit-handle-field'), 'ardit');
    expect(_fieldText(tester, 'daily-fuel-calories'), '2500');
    expect(_fieldText(tester, 'daily-fuel-protein'), '150');

    await _enter(tester, 'edit-name-field', 'Sam');
    await _enter(tester, 'edit-handle-field', 'Sam.Lifts');
    await tester.tap(find.byKey(const ValueKey<String>('edit-badge-gold')));
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('edit-goal-plus')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('edit-goal-plus')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('edit-goal-plus')));
    await tester.pump();
    await _enter(tester, 'daily-fuel-calories', '2400');
    await _enter(tester, 'daily-fuel-protein', '180');

    await tester.tap(find.byKey(const ValueKey<String>('save-profile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(state.settings.name, 'Sam');
    expect(state.settings.handle, 'Sam.Lifts');
    expect(state.settings.photo, _photo);
    expect(state.settings.badge, 'gold');
    expect(state.settings.weeklyGoal, 6);
    expect(state.settings.dailyCalories, 2400);
    expect(state.settings.dailyProtein, 180);
    expect(find.text('Sam'), findsOneWidget);
    expect(find.text('@Sam.Lifts'), findsOneWidget);

    // The new profile fields must survive the stored JSON, not only the widget.
    final UserSettings stored = UserSettings.fromJson(state.settings.toJson());
    expect(stored.name, 'Sam');
    expect(stored.handle, 'Sam.Lifts');
    expect(stored.badge, 'gold');
    expect(stored.dailyCalories, 2400);
    expect(stored.dailyProtein, 180);
  });

  testWidgets("a profile weight edit adds today's weigh-in", (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openSettings(tester, state);
    expect(state.weightsOldestFirst.last.weight, 76);

    await tester.tap(find.byKey(const ValueKey<String>('edit-profile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('edit-weight-plus')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('edit-weight-plus')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('edit-weight-plus')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('save-profile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(state.settings.weightKg, 77);
    expect(state.weightEntries.length, 1);
    expect(state.weightsOldestFirst.last.weight, 77);

    expect(_inPill('profile-stat-weight', '77 kg'), findsOneWidget);
  });

  testWidgets('picking a goal on Settings records the phase', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openSettings(tester, state);

    final Finder strip = find.byKey(const ValueKey<String>('settings-goal'));
    await tester.ensureVisible(strip);
    await tester.tap(strip);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Build muscle'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(state.settings.goal, 'build');
    expect(state.settings.goalPhases, hasLength(1));
    expect(state.settings.goalPhases.single.goal, 'build');
    expect(state.settings.goalPhases.single.inferred, isFalse);
  });

  testWidgets('the theme switch changes the app mode', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openSettings(tester, state);

    await tester.tap(find.byKey(const ValueKey<String>('settings-theme-dark')));
    await tester.pump();
    expect(state.theme.value, ThemeMode.dark);

    await tester.tap(
      find.byKey(const ValueKey<String>('settings-theme-light')),
    );
    await tester.pump();
    expect(state.theme.value, ThemeMode.light);
  });

  testWidgets('daily fuel is one strip and saves both targets', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openSettings(tester, state);

    await tester.tap(find.byKey(const ValueKey<String>('settings-daily-fuel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // The suggested action lives inside the sheet, not on the profile page.
    expect(
      find.byKey(const ValueKey<String>('daily-fuel-suggested')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('daily-fuel-suggested')),
    );
    await tester.pump();
    expect(
      _fieldText(tester, 'daily-fuel-calories'),
      '${suggestedCalories(76, 'maintain')}',
    );
    expect(
      _fieldText(tester, 'daily-fuel-protein'),
      '${suggestedProtein(76, 'maintain')}',
    );

    await _enter(tester, 'daily-fuel-calories', '2300');
    await _enter(tester, 'daily-fuel-protein', '170');
    await tester.tap(find.byKey(const ValueKey<String>('save-daily-fuel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(state.settings.dailyCalories, 2300);
    expect(state.settings.dailyProtein, 170);
  });

  testWidgets('API keys opens its own page and saves a key', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    addTearDown(() => state.saveFoodKeys(const FoodKeys()));
    await _openSettings(tester, state);

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('settings-api-keys')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('settings-api-keys')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const ValueKey<String>('api-keys-page')), findsOneWidget);
    expect(find.text('AI ASSISTANT'), findsOneWidget);
    expect(find.text('FOOD DATABASES'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('settings-key-usda')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('settings-key-usda')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await _enter(tester, 'db-key-field', 'usa-test-key');
    await tester.tap(find.byKey(const ValueKey<String>('save-key')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(state.foodKeys.usda, 'usa-test-key');
    expect(AppKeys.usda, 'usa-test-key');
    expect(FoodKeys.fromJson(state.foodKeys.toJson()).usda, 'usa-test-key');
  });

  testWidgets('data opens its own page with export and restore', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openSettings(tester, state);

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('settings-data')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('settings-data')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const ValueKey<String>('data-page')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('settings-export')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('settings-restore')),
      findsOneWidget,
    );
    expect(find.text('BACKUP'), findsOneWidget);
  });

  testWidgets('the page and sub-pages have no layout error at 360 px', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byTooltip('Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey<String>('edit-profile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey<String>('edit-sex')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('save-profile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('settings-api-keys')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('settings-api-keys')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey<String>('settings-key-gemini')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(
      find.byKey(const ValueKey<String>('settings-subpage-back')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('settings-data')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('settings-data')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the edit sheet stays usable with the keyboard open', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _openSettings(tester, state);
    tester.view.physicalSize = const Size(360, 800);
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey<String>('edit-profile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    addTearDown(tester.view.resetViewInsets);
    await tester.tap(_field('edit-name-field'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey<String>('save-profile')), findsOneWidget);
  });
}
