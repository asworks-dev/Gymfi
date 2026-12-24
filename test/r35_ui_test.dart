// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/models/ai_config.dart';
import 'package:gymfi_flutter/models/app_backup.dart';
import 'package:gymfi_flutter/models/backup_secrets.dart';
import 'package:gymfi_flutter/models/custom_food.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/progress_photo.dart';
import 'package:gymfi_flutter/models/user_settings.dart';
import 'package:gymfi_flutter/models/weight_entry.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/screens/data_screen.dart';
import 'package:gymfi_flutter/services/key_vault.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppBackup _backup() => AppBackup(
  timestamp: '2026-12-13T12:00:00.000',
  settings: const UserSettings(name: 'Ardit'),
  logs: const <FoodEntry>[],
  customFoods: const <CustomFood>[],
  workoutSplit: WorkoutSplit.initial,
  workoutLogs: const <WorkoutLog>[],
  weightEntries: const <WeightEntry>[],
  progressPhotos: const <ProgressPhoto>[],
);

Widget _data(AppState state, {Future<AppBackup?> Function()? pick}) {
  return AppScope(
    state: state,
    child: MaterialApp(
      theme: buildAppTheme(AppColors.light),
      home: DataScreen(pickBackup: pick),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('export asks about API keys and warns before they are added', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await AppState.bootstrap(vault: MemoryKeyVault());
    await state.saveAiConfig(const AiConfig(geminiKey: 'AIza-secret-1234'));

    await tester.pumpWidget(_data(state));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('settings-export')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('EXPORT BACKUP'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('data-export-without-keys')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('data-export-with-keys')),
      findsOneWidget,
    );
    expect(find.textContaining('NOT ENCRYPTED'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey<String>('data-export-with-keys')),
    );
    await tester.pump();

    expect(find.textContaining('NOT ENCRYPTED'), findsOneWidget);
    expect(find.textContaining('Gemini'), findsWidgets);
    expect(find.textContaining('Do not share this file'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a ZIP with keys asks before restoring them', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await AppState.bootstrap(vault: MemoryKeyVault());
    final AppBackup incoming = _backup().withSecrets(
      const BackupSecrets(gemini: 'AIza-secret-1234'),
    );

    await tester.pumpWidget(_data(state, pick: () async => incoming));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('settings-restore')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('RESTORE API KEYS TOO?'), findsOneWidget);
    expect(find.textContaining('••••1234'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('confirm-sheet-ok')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
