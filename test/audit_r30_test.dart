// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/config/keys.dart';
import 'package:gymfi_flutter/models/ai_chat.dart';
import 'package:gymfi_flutter/models/ai_config.dart';
import 'package:gymfi_flutter/models/app_backup.dart';
import 'package:gymfi_flutter/models/catalog_exercise.dart';
import 'package:gymfi_flutter/models/custom_food.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/food_keys.dart';
import 'package:gymfi_flutter/models/food_result.dart';
import 'package:gymfi_flutter/models/goal_phase.dart';
import 'package:gymfi_flutter/models/manual_lift.dart';
import 'package:gymfi_flutter/models/progress_photo.dart';
import 'package:gymfi_flutter/models/recipe.dart';
import 'package:gymfi_flutter/models/routine.dart';
import 'package:gymfi_flutter/models/session_draft.dart';
import 'package:gymfi_flutter/models/user_settings.dart';
import 'package:gymfi_flutter/models/weight_entry.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/screens/api_keys_screen.dart';
import 'package:gymfi_flutter/services/backup_service.dart';
import 'package:gymfi_flutter/services/barcode_service.dart';
import 'package:gymfi_flutter/services/food_service.dart';
import 'package:gymfi_flutter/services/key_vault.dart';
import 'package:gymfi_flutter/services/photo_store.dart';
import 'package:gymfi_flutter/services/storage_service.dart';
import 'package:gymfi_flutter/sheets/search_sheet.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/theme/app_theme.dart';
import 'package:gymfi_flutter/util/weight_range.dart';
import 'package:gymfi_flutter/widgets/common.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state({KeyVault? vault}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppState state = await AppState.bootstrap(vault: vault);
  state.saveSettings(
    state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
  );
  return state;
}

FoodDraft _draft(String name) => FoodDraft(
  name: name,
  amount: 100,
  amountType: 'grams',
  calories: 100,
  protein: 10,
  carbs: 10,
  fats: 1,
  sodium: 2,
);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(430, 932);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _host(AppState state, Widget child) => AppScope(
  state: state,
  child: MaterialApp(theme: buildAppTheme(AppColors.light), home: child),
);

const Exercise _bench = Exercise(
  id: 'bench',
  name: 'Barbell Bench Press',
  sets: 1,
  reps: '10',
  weight: 60,
  unit: 'kg',
);

class _NoSnapshotStorage extends StorageService {
  _NoSnapshotStorage(super.prefs);

  @override
  Future<bool> write(String key, String value) async {
    if (key == StorageService.kPreRestore) return false;
    return super.write(key, value);
  }
}

/// Keeps data URLs as they are, so a round trip can be checked without files.
class _DataPhotoStore extends PhotoStore {
  const _DataPhotoStore();

  @override
  Future<String> toDataUrl(String ref) async => ref;

  @override
  Future<String> fromDataUrl(String dataUrl) async => dataUrl;

  @override
  Future<void> delete(String ref) async {}
}

class _HangingClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      Completer<http.StreamedResponse>().future;
}

class _FoodClient extends http.BaseClient {
  _FoodClient({this.withUsdaFood = false});

  final bool withUsdaFood;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final String body =
        withUsdaFood && request.url.host.contains('nal.usda.gov')
        ? jsonEncode(<String, dynamic>{
            'foods': <Map<String, dynamic>>[
              <String, dynamic>{
                'description': 'Apple',
                'foodNutrients': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'nutrientName': 'Energy',
                    'value': 52,
                    'unitName': 'KCAL',
                  },
                  <String, dynamic>{'nutrientName': 'Protein', 'value': 0.3},
                ],
              },
            ],
          })
        : '{}';
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(body)),
      200,
    );
  }
}

void main() {
  testWidgets('2x text on 320 px does not overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final AppState state = await _state();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('CURRENT PROGRESS'), findsOneWidget);
    expect(find.text('BODYWEIGHT'), findsOneWidget);
  });

  testWidgets('onboarding import fits 2x text on 320 px', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap(vault: MemoryKeyVault());
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey<String>('onboarding-import')),
      findsOneWidget,
    );
    expect(find.text('Skip'), findsOneWidget);
  });

  test('API keys are stored in the secure vault', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MemoryKeyVault vault = MemoryKeyVault();
    final AppState state = await AppState.bootstrap(vault: vault);
    state.saveAiConfig(
      const AiConfig(geminiKey: 'ai-secret', groqKey: 'groq-secret'),
    );
    state.saveFoodKeys(
      const FoodKeys(usda: 'usda-secret', spoonacular: 'spoon-secret'),
    );
    await Future<void>.delayed(Duration.zero);
    await state.persistNow();

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(StorageService.kAi)!.contains('ai-secret'), isFalse);
    expect(
      prefs.getString(StorageService.kFoodKeys)!.contains('usda-secret'),
      isFalse,
    );
    expect(vault.values[VaultKeys.aiGemini], 'ai-secret');
    expect(vault.values[VaultKeys.aiGroq], 'groq-secret');
    expect(vault.values[VaultKeys.foodUsda], 'usda-secret');
    expect(vault.values[VaultKeys.foodSpoonacular], 'spoon-secret');

    final AppState reloaded = await AppState.bootstrap(vault: vault);
    expect(reloaded.aiConfig.geminiKey, 'ai-secret');
    expect(reloaded.aiConfig.groqKey, 'groq-secret');
    expect(reloaded.foodKeys.usda, 'usda-secret');
    expect(reloaded.foodKeys.spoonacular, 'spoon-secret');
  });

  test('old plain keys migrate to the secure vault', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      StorageService.kAi: jsonEncode(
        const AiConfig(geminiKey: 'old-ai', groqKey: 'old-groq').toJson(),
      ),
      StorageService.kFoodKeys: jsonEncode(
        const FoodKeys(usda: 'old-usda', spoonacular: 'old-spoon').toJson(),
      ),
    });
    final MemoryKeyVault vault = MemoryKeyVault();
    final AppState state = await AppState.bootstrap(vault: vault);

    expect(state.aiConfig.geminiKey, 'old-ai');
    expect(state.foodKeys.usda, 'old-usda');
    expect(vault.values[VaultKeys.aiGemini], 'old-ai');
    expect(vault.values[VaultKeys.aiGroq], 'old-groq');
    expect(vault.values[VaultKeys.foodUsda], 'old-usda');
    expect(vault.values[VaultKeys.foodSpoonacular], 'old-spoon');

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(StorageService.kAi)!.contains('old-ai'), isFalse);
    expect(
      prefs.getString(StorageService.kFoodKeys)!.contains('old-usda'),
      isFalse,
    );
  });

  test('a restore can continue without a snapshot', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final AppState state = AppState(
      _NoSnapshotStorage(prefs),
      const _DataPhotoStore(),
      MemoryKeyVault(),
    );
    await state.load();
    state.saveSettings(
      state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
    );
    state.addLog(_draft('Old'));
    final AppBackup backup = await state.buildBackup();
    state.addLog(_draft('New'));

    expect(await state.restore(backup), isFalse);
    expect(state.restoreSnapshotFailed, isTrue);
    expect(state.logs.map((FoodEntry entry) => entry.name), contains('New'));
    expect(state.hasPreRestore, isFalse);

    expect(await state.restore(backup, allowWithoutSnapshot: true), isTrue);
    expect(state.restoreSnapshotFailed, isFalse);
    expect(state.logs.single.name, 'Old');
  });

  test('the backup format is versioned', () async {
    final AppBackup backup = AppBackup(
      timestamp: '2026-12-12T10:00:00.000Z',
      settings: const UserSettings(name: 'Ardit', onboardingComplete: true),
      logs: <FoodEntry>[],
      customFoods: <CustomFood>[],
      workoutSplit: WorkoutSplit.initial,
      workoutLogs: <WorkoutLog>[],
      weightEntries: <WeightEntry>[],
      progressPhotos: <ProgressPhoto>[],
    );
    const BackupService service = BackupService();
    expect(backup.version, '1.1');
    expect(service.decode(service.encode(backup)).version, '1.1');

    final Map<String, dynamic> old = backup.toJson()..['version'] = '1.0';
    expect(service.decode(jsonEncode(old)).version, '1.0');
    expect(
      service.decode(jsonEncode(old)).aiSettings.geminiModel,
      AiConfig.defaultGeminiModel,
    );

    old['version'] = '1.2';
    expect(() => service.decode(jsonEncode(old)), throwsFormatException);
    old['version'] = '2.0';
    expect(() => service.decode(jsonEncode(old)), throwsFormatException);
  });

  test('a missing food key is not a failure', () {
    const FoodSearchReport report = FoodSearchReport(
      results: <FoodResult>[],
      counts: <String, int>{},
      failed: <String>[],
      unconfigured: <String>['USDA'],
    );
    expect(searchEmptyMessage(report), contains('USDA IS OPTIONAL'));
    expect(searchEmptyMessage(report), isNot(contains('COULD NOT REACH')));

    const FoodSearchReport both = FoodSearchReport(
      results: <FoodResult>[],
      counts: <String, int>{},
      failed: <String>['Open Food Facts'],
      unconfigured: <String>['USDA'],
    );
    expect(searchEmptyMessage(both), contains('COULD NOT REACH'));
    expect(searchEmptyMessage(both), contains('USDA IS OPTIONAL'));
  });

  testWidgets('the log button follows the chosen date', (
    WidgetTester tester,
  ) async {
    _phone(tester);
    tester.view.physicalSize = const Size(430, 1400);
    final AppState state = await _state();
    final WorkoutDay day = WorkoutDay(
      id: 'd1',
      title: 'Push Day',
      exercises: const <Exercise>[_bench],
    );
    state.setSplit(
      WorkoutSplit(name: 'Test', isConfigured: true, days: <WorkoutDay>[day]),
    );
    final WorkoutDay live = state.workoutSplit.days.single;
    state.updateDraftSet(live, _bench, 0, weight: 60, reps: 10, done: true);
    final DateTime now = DateTime.now();
    final DateTime yesterday = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(const Duration(days: 1));
    expect(state.completeWorkout(live, date: yesterday), isNotNull);

    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('nav-train')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('train-session-date')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const ValueKey<String>('train-session-date')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    if (yesterday.month != now.month) {
      final Finder previous = find.byTooltip('Previous month');
      if (previous.evaluate().isNotEmpty) {
        await tester.tap(previous);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }
    }
    await tester.tap(find.text('${yesterday.day}').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('OK'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('train-log-day')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('DAY LOGGED'), findsOneWidget);
    final PrimaryButton button = tester.widget<PrimaryButton>(
      find.byKey(const ValueKey<String>('train-log-day')),
    );
    expect(button.onPressed, isNull);
  });

  test('a missing key does not poison the search cache', () async {
    AppKeys.applyFoodKeys(usda: '', spoonacular: '');
    addTearDown(() => AppKeys.applyFoodKeys(usda: '', spoonacular: ''));
    final FoodSearchReport empty = await FoodService(client: _FoodClient())
        .searchAll('cache probe food');
    expect(empty.unconfigured, contains('USDA'));

    AppKeys.applyFoodKeys(usda: 'test-usda', spoonacular: '');
    final FoodSearchReport found = await FoodService(
      client: _FoodClient(withUsdaFood: true),
    ).searchAll('cache probe food');
    expect(found.results, isNotEmpty);
    expect(found.results.first.name, 'Apple');
  });

  test('a 1.0 backup keeps the device theme and AI model', () async {
    final AppState state = await _state();
    state.setThemeMode(ThemeMode.dark);
    state.saveAiConfig(
      const AiConfig(geminiModel: 'current-model', webSearch: false),
    );
    final AppBackup legacy = AppBackup(
      version: '1.0',
      timestamp: '2026-01-01T10:00:00.000Z',
      settings: const UserSettings(name: 'Ardit', onboardingComplete: true),
      logs: const <FoodEntry>[],
      customFoods: const <CustomFood>[],
      workoutSplit: WorkoutSplit.initial,
      workoutLogs: const <WorkoutLog>[],
      weightEntries: const <WeightEntry>[],
      progressPhotos: const <ProgressPhoto>[],
    );
    expect(await state.restore(legacy, keepSnapshot: false), isTrue);
    expect(state.theme.value, ThemeMode.dark);
    expect(state.aiConfig.geminiModel, 'current-model');
    expect(state.aiConfig.webSearch, isFalse);
  });

  test('the weight trend period filters weigh-ins', () {
    final DateTime now = DateTime(2026, 6, 15);
    final List<WeightEntry> weights = <WeightEntry>[
      WeightEntry(id: 'a', date: '2025-01-01', weight: 90, unit: 'kg'),
      WeightEntry(id: 'b', date: '2025-09-01', weight: 86, unit: 'kg'),
      WeightEntry(id: 'c', date: '2026-03-20', weight: 82, unit: 'kg'),
      WeightEntry(id: 'd', date: '2026-06-01', weight: 80, unit: 'kg'),
    ];
    expect(
      weightsForPeriod(weights, WeightPeriod.month, now: now).single.id,
      'd',
    );
    expect(
      weightsForPeriod(
        weights,
        WeightPeriod.threeMonths,
        now: now,
      ).map((WeightEntry e) => e.id),
      <String>['c', 'd'],
    );
    expect(weightsForPeriod(weights, WeightPeriod.year, now: now).length, 3);
    expect(weightsForPeriod(weights, WeightPeriod.all, now: now).length, 4);
  });

  test('an undated meal is repaired on load', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      StorageService.kSettings: jsonEncode(
        const UserSettings(name: 'Ardit', onboardingComplete: true).toJson(),
      ),
      StorageService.kLogs: jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'old',
          'name': 'Oats',
          'calories': 150,
          'protein': 5,
          'carbs': 20,
          'fats': 3,
          'sodium': 1,
          'amount': 100,
          'amountType': 'grams',
        },
      ]),
    });
    final AppState state = await AppState.bootstrap();

    expect(state.logs.single.timestamp, greaterThan(0));
    expect(state.recentLogs.single.name, 'Oats');
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(
      (jsonDecode(
        prefs.getString(StorageService.kLogs)!,
      ) as List).single['timestamp'],
      greaterThan(0),
    );
  });

  test('a search result can be saved to the vault', () {
    const FoodResult food = FoodResult(
      name: 'Chicken breast',
      caloriesPer100g: 165,
      proteinPer100g: 31,
      carbsPer100g: 0,
      fatsPer100g: 3.6,
      sodiumPer100g: 74,
      measures: <FoodMeasure>[FoodMeasure(label: '100g', gramWeight: 100)],
      source: 'USDA',
    );
    final CustomFood saved = customFoodFromResult(food, id: 'food-1');
    expect(saved.id, 'food-1');
    expect(saved.name, 'Chicken breast');
    expect(saved.calories, 165);
    expect(saved.protein, 31);
    expect(saved.servingSizeGrams, 100);
    expect(saved.unitName, '100g');
  });

  test('the set cap reports its limit', () async {
    final AppState state = await _state();
    final WorkoutDay day = WorkoutDay(
      id: 'd1',
      title: 'Push Day',
      exercises: const <Exercise>[_bench],
    );
    state.setSplit(
      WorkoutSplit(name: 'Test', isConfigured: true, days: <WorkoutDay>[day]),
    );
    final WorkoutDay live = state.workoutSplit.days.single;
    while (state.setsFor(live, _bench).length < 30) {
      expect(state.addDraftSet(live, _bench), isTrue);
    }
    expect(state.addDraftSet(live, _bench), isFalse);
    expect(state.setsFor(live, _bench), hasLength(30));
  });

  testWidgets('offline search is explained', (WidgetTester tester) async {
    _phone(tester);
    tester.view.physicalSize = const Size(430, 3000);
    final AppState state = await _state();
    await tester.pumpWidget(_host(state, const ApiKeysScreen()));
    await tester.pump();

    expect(find.textContaining('Offline fallback'), findsOneWidget);
  });

  test('a backup carries every personal field', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final StorageService storage = await StorageService.open();
    final AppState state = AppState(
      storage,
      const _DataPhotoStore(),
      MemoryKeyVault(),
    );
    await state.load();

    const String photo = 'data:image/jpeg;base64,PHOTO';
    const String banner = 'data:image/jpeg;base64,BANNER';
    const String demo = 'data:image/png;base64,DEMO';
    state.settings = const UserSettings(
      dailyCalories: 2800,
      dailyProtein: 180,
      name: 'Ardit',
      photo: photo,
      handle: 'ardit',
      badge: 'gold',
      banner: banner,
      unitSystem: 'lb',
      sex: 'female',
      age: 31,
      heightCm: 181,
      weightKg: 80,
      weeklyGoal: 5,
      goal: 'build',
      onboardingComplete: true,
      heatTone: 'blue',
      photosCollapsed: true,
      goalPhases: <GoalPhase>[
        GoalPhase(id: 'g1', goal: 'lose', startDate: '2026-01-01'),
        GoalPhase(id: 'g2', goal: 'build', startDate: '2026-06-01'),
      ],
      routineConfigured: true,
    );
    state.logs = const <FoodEntry>[
      FoodEntry(
        id: 'l1',
        name: 'Oats',
        calories: 150,
        protein: 5,
        carbs: 20,
        fats: 3,
        sodium: 1,
        amount: 100,
        amountType: 'grams',
        timestamp: 1765000000000,
      ),
    ];
    state.customFoods = const <CustomFood>[
      CustomFood(
        id: 'c1',
        name: 'My shake',
        calories: 300,
        protein: 30,
        carbs: 20,
        fats: 8,
        sodium: 100,
        servingSizeGrams: 100,
        servingUnitName: 'scoop',
      ),
    ];
    state.recipes = const <Recipe>[
      Recipe(
        id: 'r1',
        name: 'Rice bowl',
        ingredients: <RecipeIngredient>[
          RecipeIngredient(
            id: 'i1',
            name: 'Rice',
            amount: 100,
            calories: 130,
            protein: 3,
            carbs: 28,
            fats: 1,
            sodium: 1,
            amountType: 'grams',
          ),
        ],
        instructions: 'Cook and eat.',
        timestamp: 1765000000000,
      ),
    ];
    state.workoutSplit = const WorkoutSplit(
      name: 'Test split',
      isConfigured: true,
      days: <WorkoutDay>[
        WorkoutDay(
          id: 'd1',
          title: 'Push Day',
          icon: 'chest',
          note: 'Slow down',
          muscles: <String>['chest'],
          exercises: <Exercise>[
            Exercise(
              id: 'e1',
              name: 'Bench',
              sets: 3,
              reps: '8',
              weight: 60,
              unit: 'kg',
              catalogId: 'bench',
              demo: demo,
              note: 'Elbows in',
            ),
          ],
        ),
      ],
    );
    state.workoutLogs = const <WorkoutLog>[
      WorkoutLog(
        id: 'w1',
        date: '2026-12-01',
        dayId: 'd1',
        dayTitle: 'Push Day',
        exercises: <Exercise>[
          Exercise(
            id: 'e1',
            name: 'Bench',
            sets: 1,
            reps: '8',
            weight: 60,
            unit: 'kg',
            demo: demo,
            performedSets: <PerformedSet>[PerformedSet(weight: 60, reps: 8)],
          ),
        ],
      ),
    ];
    state.dayMarks = <String, String>{'2026-12-01': 'trained'};
    state.routine = Routine.fromDayIds(<String>['d1']);
    state.favouriteExercises = <String>{'e1'};
    state.customExercises = const <CatalogExercise>[
      CatalogExercise(
        id: 'custom-1',
        name: 'Landmine press',
        primary: 'chest',
        demo: demo,
        steps: <String>['Brace', 'Press'],
        custom: true,
      ),
    ];
    state.sessionDraft = const SessionDraft(
      dateKey: '2026-12-12',
      dayId: 'd1',
      sets: <String, List<SetEntry>>{
        'e1': <SetEntry>[SetEntry(weight: 60, reps: 8, done: true)],
      },
      done: <String>{'e1'},
      markAllTold: true,
    );
    state.manualLifts = const <ManualLift>[
      ManualLift(
        id: 'm1',
        liftId: 'bench',
        weightKg: 100,
        reps: 5,
        date: '2026-12-01',
        exerciseName: 'Bench',
        muscleId: 'chest',
      ),
    ];
    state.aiChats = const <AiChat>[
      AiChat(
        id: 'chat1',
        title: 'Bench',
        createdAt: 1,
        updatedAt: 2,
        messages: <AiChatMessage>[
          AiChatMessage(
            id: 'msg1',
            role: 'user',
            text: 'How is my bench?',
            timestamp: 3,
          ),
        ],
      ),
    ];
    state.aiConfig = const AiConfig(
      geminiKey: 'device-secret',
      groqKey: 'groq-secret',
      geminiModel: 'gemini-x',
      groqModel: 'openai/gpt-oss-120b',
      webSearch: false,
      preferredProvider: 'groq',
    );
    state.theme.value = ThemeMode.dark;
    state.weightEntries = const <WeightEntry>[
      WeightEntry(id: 'we1', date: '2026-12-01', weight: 80, unit: 'kg'),
    ];
    state.progressPhotos = const <ProgressPhoto>[
      ProgressPhoto(
        id: 'p1',
        date: '2026-12-01',
        imageUrl: 'data:image/jpeg;base64,PROGRESS',
        note: 'Front',
      ),
    ];

    final AppBackup backup = await state.buildBackup();
    expect(backup.version, '1.1');
    expect(backup.theme, 'dark');
    expect(backup.aiSettings.geminiModel, 'gemini-x');
    expect(backup.aiSettings.preferredProvider, 'groq');
    expect(backup.settings.photo, photo);
    expect(backup.settings.banner, banner);
    expect(backup.customExercises.single.demo, demo);
    expect(backup.workoutSplit.days.single.exercises.single.demo, demo);

    final String encoded = const BackupService().encode(backup);
    expect(encoded.contains('device-secret'), isFalse);
    expect(encoded.contains('groq-secret'), isFalse);
    final AppBackup decoded = const BackupService().decode(encoded);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final StorageService secondStorage = await StorageService.open();
    final AppState second = AppState(
      secondStorage,
      const _DataPhotoStore(),
      MemoryKeyVault(),
    );
    await second.load();
    await second.restore(decoded, keepSnapshot: false);

    expect(second.settings.name, 'Ardit');
    expect(second.settings.photo, photo);
    expect(second.settings.banner, banner);
    expect(second.settings.handle, 'ardit');
    expect(second.settings.badge, 'gold');
    expect(second.settings.unitSystem, 'lb');
    expect(second.settings.sex, 'female');
    expect(second.settings.age, 31);
    expect(second.settings.heightCm, 181);
    expect(second.settings.weeklyGoal, 5);
    expect(second.settings.goal, 'build');
    expect(second.settings.heatTone, 'blue');
    expect(second.settings.photosCollapsed, isTrue);
    expect(second.settings.routineConfigured, isTrue);
    expect(second.settings.goalPhases, hasLength(2));
    expect(second.logs.single.name, 'Oats');
    expect(second.logs.single.timestamp, 1765000000000);
    expect(second.customFoods.single.name, 'My shake');
    expect(second.recipes.single.ingredients.single.name, 'Rice');
    expect(second.workoutSplit.days.single.exercises.single.demo, demo);
    expect(second.workoutLogs.single.exercises.single.demo, demo);
    expect(second.dayMarks['2026-12-01'], 'trained');
    expect(second.routine.trainingDayCount, 1);
    expect(second.favouriteExercises, contains('e1'));
    expect(second.customExercises.single.demo, demo);
    expect(second.sessionDraft!.sets['e1']!.single.done, isTrue);
    expect(second.sessionDraft!.markAllTold, isTrue);
    expect(second.manualLifts.single.weightKg, 100);
    expect(second.aiChats.single.messages.single.text, 'How is my bench?');
    expect(second.aiConfig.geminiModel, 'gemini-x');
    expect(second.aiConfig.groqModel, 'openai/gpt-oss-120b');
    expect(second.aiConfig.webSearch, isFalse);
    expect(second.aiConfig.preferredProvider, 'groq');
    expect(second.aiConfig.geminiKey, isEmpty);
    expect(second.theme.value, ThemeMode.dark);
    expect(second.weightEntries.single.weight, 80);
    expect(second.weightEntries.single.date, '2026-12-01');
    expect(second.progressPhotos.single.note, 'Front');
    expect(
      second.progressPhotos.single.imageUrl,
      'data:image/jpeg;base64,PROGRESS',
    );

    expect(await second.persistNow(), isTrue);
    final AppState reloaded = AppState(
      await StorageService.open(),
      const _DataPhotoStore(),
      MemoryKeyVault(),
    );
    await reloaded.load();
    expect(reloaded.settings.name, 'Ardit');
    expect(reloaded.logs.single.name, 'Oats');
    expect(reloaded.weightEntries.single.weight, 80);
    expect(reloaded.theme.value, ThemeMode.dark);
    expect(reloaded.workoutSplit.days.single.exercises.single.demo, demo);
  });

  test('a restore cleans up old photo files', () async {
    MemoryPhotoStore.deleted.clear();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MemoryPhotoStore photos = MemoryPhotoStore();
    final AppState state = AppState(
      await StorageService.open(),
      photos,
      MemoryKeyVault(),
    );
    await state.load();
    state.settings = const UserSettings(
      name: 'Ardit',
      onboardingComplete: true,
    );
    state.progressPhotos = const <ProgressPhoto>[
      ProgressPhoto(id: 'old', date: '2026-12-01', imageUrl: 'old-photo'),
    ];
    final AppBackup backup = AppBackup(
      timestamp: '2026-12-12T10:00:00.000Z',
      settings: const UserSettings(name: 'Ardit', onboardingComplete: true),
      logs: const <FoodEntry>[],
      customFoods: const <CustomFood>[],
      workoutSplit: WorkoutSplit.initial,
      workoutLogs: const <WorkoutLog>[],
      weightEntries: const <WeightEntry>[],
      progressPhotos: const <ProgressPhoto>[
        ProgressPhoto(
          id: 'new',
          date: '2026-12-02',
          imageUrl: 'data:image/jpeg;base64,NEW',
        ),
      ],
    );

    await state.restore(backup, keepSnapshot: false);
    expect(MemoryPhotoStore.deleted, contains('old-photo'));
    expect(state.progressPhotos.single.id, 'new');

    final AppBackup second = AppBackup(
      timestamp: '2026-12-13T10:00:00.000Z',
      settings: const UserSettings(name: 'Ardit', onboardingComplete: true),
      logs: const <FoodEntry>[],
      customFoods: const <CustomFood>[],
      workoutSplit: WorkoutSplit.initial,
      workoutLogs: const <WorkoutLog>[],
      weightEntries: const <WeightEntry>[],
      progressPhotos: const <ProgressPhoto>[
        ProgressPhoto(
          id: 'newer',
          date: '2026-12-03',
          imageUrl: 'data:image/jpeg;base64,NEWER',
        ),
      ],
    );
    await state.restore(second, keepSnapshot: false);
    expect(MemoryPhotoStore.deleted, contains('data:image/jpeg;base64,NEW'));
    expect(state.progressPhotos.single.id, 'newer');
  });

  test('a barcode lookup is bounded', () async {
    AppKeys.applyFoodKeys(usda: '', spoonacular: '');
    final BarcodeService service = BarcodeService(
      client: _HangingClient(),
      timeout: const Duration(milliseconds: 60),
    );
    final BarcodeLookup? result = await service
        .lookup('0123456789012')
        .timeout(const Duration(seconds: 2));
    expect(result, isNull);
  });

  testWidgets('onboarding can import a backup', (WidgetTester tester) async {
    _phone(tester);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap(vault: MemoryKeyVault());
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump();

    expect(
      find.byKey(const ValueKey<String>('onboarding-import')),
      findsOneWidget,
    );
    expect(state.settings.isConfigured, isFalse);

    final AppBackup backup = AppBackup(
      timestamp: '2026-12-12T10:00:00.000Z',
      settings: const UserSettings(name: 'Restored', onboardingComplete: true),
      logs: <FoodEntry>[],
      customFoods: <CustomFood>[],
      workoutSplit: WorkoutSplit.initial,
      workoutLogs: <WorkoutLog>[],
      weightEntries: <WeightEntry>[],
      progressPhotos: <ProgressPhoto>[],
    );
    expect(await state.restore(backup, keepSnapshot: false), isTrue);
    expect(state.settings.isConfigured, isTrue);
  });
}

class MemoryPhotoStore extends PhotoStore {
  const MemoryPhotoStore();

  static final Set<String> deleted = <String>{};

  @override
  Future<String> toDataUrl(String ref) async => ref;

  @override
  Future<String> fromDataUrl(String dataUrl) async => dataUrl;

  @override
  Future<void> delete(String ref) async {
    deleted.add(ref);
  }
}
