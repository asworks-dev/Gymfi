// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/ai/ai_toolbox.dart';
import 'package:gymfi_flutter/models/ai_chat.dart';
import 'package:gymfi_flutter/models/app_backup.dart';
import 'package:gymfi_flutter/models/catalog_exercise.dart';
import 'package:gymfi_flutter/models/custom_food.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/food_result.dart';
import 'package:gymfi_flutter/models/manual_lift.dart';
import 'package:gymfi_flutter/models/progress_photo.dart';
import 'package:gymfi_flutter/models/recipe.dart';
import 'package:gymfi_flutter/models/user_settings.dart';
import 'package:gymfi_flutter/models/weight_entry.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/screens/ai_chat_screen.dart';
import 'package:gymfi_flutter/screens/data_screen.dart';
import 'package:gymfi_flutter/sheets/custom_db_sheet.dart';
import 'package:gymfi_flutter/services/barcode_service.dart';
import 'package:gymfi_flutter/services/food_service.dart';
import 'package:gymfi_flutter/services/key_vault.dart';
import 'package:gymfi_flutter/sheets/scanner_sheet.dart';
import 'package:gymfi_flutter/sheets/search_sheet.dart';
import 'package:gymfi_flutter/widgets/common.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/theme/app_theme.dart';
import 'package:gymfi_flutter/util/backup_merge.dart';
import 'package:gymfi_flutter/widgets/ai_artifact_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppState state = await AppState.bootstrap(vault: MemoryKeyVault());
  state.saveSettings(
    state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
  );
  return state;
}

FoodEntry _meal(String id, String name, {double calories = 100}) =>
    FoodEntry(
      id: id,
      name: name,
      calories: calories,
      protein: 10,
      carbs: 5,
      fats: 2,
      sodium: 1,
      amount: 100,
      amountType: 'grams',
      timestamp: 1765000000000,
    );

AppBackup _backup({
  String name = 'Backup',
  List<FoodEntry> logs = const <FoodEntry>[],
  List<Recipe> recipes = const <Recipe>[],
  List<CustomFood> foods = const <CustomFood>[],
  List<WorkoutLog> workoutLogs = const <WorkoutLog>[],
  List<WeightEntry> weights = const <WeightEntry>[],
  List<ProgressPhoto> photos = const <ProgressPhoto>[],
  List<ManualLift> manualLifts = const <ManualLift>[],
  List<CatalogExercise> customExercises = const <CatalogExercise>[],
  List<AiChat> chats = const <AiChat>[],
  Map<String, String> dayMarks = const <String, String>{},
  String timestamp = '2026-12-12T10:00:00.000Z',
}) => AppBackup(
  timestamp: timestamp,
  settings: UserSettings(name: name, onboardingComplete: true),
  logs: logs,
  customFoods: foods,
  workoutSplit: WorkoutSplit.initial,
  workoutLogs: workoutLogs,
  weightEntries: weights,
  progressPhotos: photos,
  recipes: recipes,
  manualLifts: manualLifts,
  customExercises: customExercises,
  aiChats: chats,
  dayMarks: dayMarks,
);

class _MissBarcode extends BarcodeService {
  @override
  Future<BarcodeLookup?> lookup(
    String barcode, {
    void Function(String)? onProgress,
  }) async => null;
}

class _EmptyFoodService extends FoodService {
  @override
  Future<FoodSearchReport> searchAll(String query) async => const FoodSearchReport(
    results: <FoodResult>[],
    counts: <String, int>{},
    failed: <String>[],
    unconfigured: <String>[],
  );
}

void main() {
  test('merge keeps both vaults and skips duplicates', () {
    final AppBackup current = _backup(
      name: 'Ardit',
      logs: <FoodEntry>[_meal('a', 'Oats')],
      recipes: <Recipe>[_recipe('r1', 'Oats Bowl')],
    );
    final AppBackup incoming = _backup(
      name: 'Other',
      logs: <FoodEntry>[_meal('b', 'Rice'), _meal('a', 'Oats')],
      recipes: <Recipe>[_recipe('r2', 'Pasta')],
    );
    final BackupMergeResult result = mergeBackups(
      current: current,
      incoming: incoming,
      newId: () => 'new',
    );
    expect(result.backup.settings.name, 'Ardit');
    expect(result.backup.logs.map((FoodEntry e) => e.name), <String>['Oats', 'Rice']);
    expect(result.backup.recipes, hasLength(2));
    expect(result.added, 2);
  });

  test('merge carries every kind and skips repeated days and sessions', () {
    final AppBackup current = _backup(
      name: 'Ardit',
      logs: <FoodEntry>[_meal('a', 'Oats')],
      foods: <CustomFood>[_food('f1', 'Oats')],
      weights: const <WeightEntry>[
        WeightEntry(id: 'w1', date: '2026-01-01', weight: 80, unit: 'kg'),
      ],
      workoutLogs: const <WorkoutLog>[
        WorkoutLog(
          id: 's1',
          date: '2026-01-01',
          dayId: 'd1',
          dayTitle: 'Push',
          exercises: <Exercise>[],
        ),
      ],
      photos: const <ProgressPhoto>[
        ProgressPhoto(id: 'p1', date: '2026-01-01', imageUrl: 'old'),
      ],
      manualLifts: const <ManualLift>[
        ManualLift(
          id: 'm1',
          liftId: 'bench',
          weightKg: 100,
          reps: 5,
          date: '2026-01-01',
        ),
      ],
      customExercises: const <CatalogExercise>[
        CatalogExercise(id: 'e1', name: 'Press', primary: 'chest'),
      ],
      chats: const <AiChat>[
        AiChat(
          id: 'c1',
          title: 'Old chat',
          createdAt: 1,
          updatedAt: 1,
          messages: <AiChatMessage>[],
        ),
      ],
      dayMarks: const <String, String>{'2026-01-01': 'done'},
    );
    final AppBackup incoming = _backup(
      name: 'Other',
      logs: <FoodEntry>[_meal('a', 'Oats'), _meal('b', 'Rice')],
      foods: <CustomFood>[_food('f1', 'Oats'), _food('f2', 'Rice')],
      weights: const <WeightEntry>[
        WeightEntry(id: 'w1', date: '2026-01-01', weight: 75, unit: 'kg'),
        WeightEntry(id: 'w2', date: '2026-01-02', weight: 79, unit: 'kg'),
      ],
      workoutLogs: const <WorkoutLog>[
        WorkoutLog(
          id: 's1',
          date: '2026-01-01',
          dayId: 'd1',
          dayTitle: 'Push',
          exercises: <Exercise>[],
        ),
        WorkoutLog(
          id: 's2',
          date: '2026-01-02',
          dayId: 'd2',
          dayTitle: 'Pull',
          exercises: <Exercise>[],
        ),
      ],
      photos: const <ProgressPhoto>[
        ProgressPhoto(id: 'p1', date: '2026-01-01', imageUrl: 'old'),
        ProgressPhoto(id: 'p2', date: '2026-01-02', imageUrl: 'new'),
      ],
      manualLifts: const <ManualLift>[
        ManualLift(
          id: 'm1',
          liftId: 'bench',
          weightKg: 100,
          reps: 5,
          date: '2026-01-01',
        ),
        ManualLift(
          id: 'm2',
          liftId: 'squat',
          weightKg: 140,
          reps: 3,
          date: '2026-01-02',
        ),
      ],
      customExercises: const <CatalogExercise>[
        CatalogExercise(id: 'e1', name: 'Press', primary: 'chest'),
        CatalogExercise(id: 'e2', name: 'Row', primary: 'back'),
      ],
      chats: const <AiChat>[
        AiChat(
          id: 'c1',
          title: 'Old chat',
          createdAt: 1,
          updatedAt: 1,
          messages: <AiChatMessage>[],
        ),
        AiChat(
          id: 'c2',
          title: 'New chat',
          createdAt: 2,
          updatedAt: 2,
          messages: <AiChatMessage>[],
        ),
      ],
      dayMarks: const <String, String>{
        '2026-01-01': 'missed',
        '2026-01-02': 'done',
      },
    );
    final BackupMergeResult result = mergeBackups(
      current: current,
      incoming: incoming,
      newId: () => 'new',
    );
    expect(result.backup.settings.name, 'Ardit');
    expect(result.backup.logs, hasLength(2));
    expect(result.backup.customFoods, hasLength(2));
    expect(result.backup.weightEntries, hasLength(2));
    expect(result.backup.weightEntries.first.weight, 80);
    expect(result.backup.workoutLogs, hasLength(2));
    expect(result.backup.progressPhotos, hasLength(2));
    expect(result.backup.manualLifts, hasLength(2));
    expect(result.backup.customExercises, hasLength(2));
    expect(result.backup.aiChats, hasLength(2));
    expect(result.backup.dayMarks, hasLength(2));
    expect(result.backup.dayMarks['2026-01-01'], 'done');
    expect(result.added, 9);
  });

  test('merge resolves a conflicting id', () {
    final AppBackup current = _backup(
      logs: <FoodEntry>[_meal('same', 'Oats')],
    );
    final AppBackup incoming = _backup(
      logs: <FoodEntry>[_meal('same', 'Rice')],
    );
    final BackupMergeResult result = mergeBackups(
      current: current,
      incoming: incoming,
      newId: () => 'fresh-id',
    );
    expect(result.backup.logs, hasLength(2));
    expect(result.backup.logs.last.name, 'Rice');
    expect(result.backup.logs.last.id, 'fresh-id');
    expect(result.added, 1);
  });

  testWidgets('Data offers merge and replace when the device has data', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    state.addLog(
      const FoodDraft(
        name: 'Oats',
        amount: 100,
        amountType: 'grams',
        calories: 100,
        protein: 10,
        carbs: 5,
        fats: 2,
        sodium: 1,
      ),
    );
    final AppBackup incoming = _backup(logs: <FoodEntry>[_meal('b', 'Rice')]);
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: DataScreen(pickBackup: () async => incoming),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('settings-restore')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey<String>('data-merge')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('data-replace')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('data-merge')));
    await tester.pump(const Duration(seconds: 2));
    expect(state.logs, hasLength(2));
    expect(state.logs.any((FoodEntry e) => e.name == 'Rice'), isTrue);
  });

  testWidgets('a missed barcode can ask the AI', (WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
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
          home: Scaffold(body: ScannerSheet(barcodes: _MissBarcode())),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).first, '0000000000000');
    await tester.tap(find.byIcon(Icons.check_rounded).first);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey<String>('barcode-ask-ai')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('barcode-ask-ai')));
    await tester.pump(const Duration(seconds: 1));
    final AiChatScreen chat = tester.widget<AiChatScreen>(
      find.byType(AiChatScreen),
    );
    expect(chat.initialMessage, contains('0000000000000'));
  });

  testWidgets('Quick Search finds a saved recipe', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    final Recipe recipe = _recipe('r1', 'Oats Bowl');
    state.addRecipe(recipe);
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: const Scaffold(body: SearchSheet(initialQuery: 'o')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('OATS BOWL'), findsOneWidget);
    await tester.tap(find.text('OATS BOWL'));
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('search-recipe-log')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey<String>('search-recipe-log')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(state.logs.single.name, 'Oats');
  });

  testWidgets('Vault save enables after a name and calories', (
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
          home: const Scaffold(body: CustomDbSheet()),
        ),
      ),
    );
    await tester.tap(find.text('ADD NEW ENTRY'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(0), 'Oats');
    await tester.enterText(find.byType(TextField).at(1), '380');
    await tester.pump();
    final Finder save = find.byType(PrimaryButton);
    expect(tester.widget<PrimaryButton>(save).onPressed, isNotNull);
    await tester.tap(save);
    await tester.pump(const Duration(milliseconds: 300));
    expect(state.customFoods.single.name, 'Oats');
    expect(state.customFoods.single.calories, 380);
  });

  testWidgets('Quick Search explains what works without keys', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: const Scaffold(body: SearchSheet()),
        ),
      ),
    );
    await tester.pump();
    expect(
      find.textContaining('YOUR VAULT AND RECIPES ARE READY TO LOG'),
      findsOneWidget,
    );
    expect(
      find.textContaining('USDA AND SPOONACULAR ARE OPTIONAL'),
      findsOneWidget,
    );
  });

  test('AI search sees the Vault, recipes and today', () async {
    final AppState state = await _state();
    state.addCustomFood(_food('v1', 'Oats'));
    state.addRecipe(_recipe('r1', 'Oats Bowl'));
    state.addLog(
      const FoodDraft(
        name: 'Oats',
        amount: 100,
        amountType: 'grams',
        calories: 100,
        protein: 10,
        carbs: 5,
        fats: 2,
        sodium: 1,
      ),
    );
    final AiToolResult result = await AiToolbox(
      state: state,
      confirmVaultWrite: (_, _) async => true,
      food: _EmptyFoodService(),
    ).run('search_food_database', <String, dynamic>{'query': 'oats'});
    expect((result.data['vault_matches'] as List<dynamic>), hasLength(1));
    expect((result.data['recipe_matches'] as List<dynamic>), hasLength(1));
    expect((result.data['today_recent'] as List<dynamic>), hasLength(1));
  });

  test('AI preview waits for the Log button', () async {
    final AppState state = await _state();
    final AiToolResult result = await AiToolbox(
      state: state,
      confirmVaultWrite: (_, _) async => true,
      food: _EmptyFoodService(),
    ).run('preview_food_log', <String, dynamic>{
      'items': <Map<String, dynamic>>[
        <String, dynamic>{
          'name': 'Tomato sauce',
          'calories': 20,
          'protein': 1,
          'amount': 2,
          'amountType': 'teaspoon',
        },
      ],
    });
    expect(state.logs, isEmpty);
    expect(result.artifact?.kind, 'proposed');
    expect(result.data['logged'], isFalse);
  });

  testWidgets('AI preview exposes a Log action', (WidgetTester tester) async {
    bool logged = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppColors.light),
        home: Scaffold(
          body: AiArtifactCard(
            artifact: const AiArtifact(
              kind: 'proposed',
              title: 'Ready to log',
              data: <String, dynamic>{
                'items': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'name': 'Tomato sauce',
                    'amount': 2,
                    'amountType': 'teaspoon',
                    'calories': 20,
                    'protein': 1,
                    'carbs': 2,
                    'fats': 0,
                  },
                ],
              },
            ),
            onLogProposal: () => logged = true,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('ai-log-proposal')));
    expect(logged, isTrue);
  });

  testWidgets('AI Log writes a multi-food proposal once', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await _state();
    final AiChat chat = state.startAiChat();
    state.addAiChatMessage(
      chat.id,
      AiChatMessage(
        id: 'm1',
        role: 'assistant',
        text: 'Ready to log',
        timestamp: 1,
        artifact: const AiArtifact(
          kind: 'proposed',
          title: 'Ready to log',
          data: <String, dynamic>{
            'items': <Map<String, dynamic>>[
              <String, dynamic>{
                'name': 'Tomato sauce',
                'amount': 2,
                'amountType': 'teaspoon',
                'calories': 20,
                'protein': 1,
                'carbs': 2,
                'fats': 0,
              },
              <String, dynamic>{
                'name': 'White cheese',
                'amount': 200,
                'amountType': 'grams',
                'calories': 500,
                'protein': 30,
                'carbs': 4,
                'fats': 40,
              },
            ],
          },
        ),
      ),
    );
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: AiChatScreen(chatId: chat.id),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('ai-log-proposal')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(state.logs, hasLength(2));
    expect(state.logs.map((FoodEntry e) => e.name), <String>[
      'Tomato sauce',
      'White cheese',
    ]);
    final AiChat saved = state.aiChatById(chat.id)!;
    expect(saved.messages.single.artifact?.kind, 'logged');
  });

  test('AI edits and deletes today\'s meals', () async {
    final AppState state = await _state();
    state.addLog(
      const FoodDraft(
        name: 'Oats',
        amount: 100,
        amountType: 'grams',
        calories: 100,
        protein: 10,
        carbs: 5,
        fats: 2,
        sodium: 1,
      ),
    );
    final String id = state.logs.single.id;
    final AiToolbox toolbox = AiToolbox(
      state: state,
      confirmVaultWrite: (_, _) async => true,
      food: _EmptyFoodService(),
    );
    await toolbox.run('update_food_log', <String, dynamic>{
      'id': id,
      'name': 'Oats and milk',
      'calories': 160,
    });
    expect(state.logs.single.name, 'Oats and milk');
    expect(state.logs.single.calories, 160);
    await toolbox.run('delete_food_log', <String, dynamic>{'id': id});
    expect(state.logs, isEmpty);
  });
}

Recipe _recipe(String id, String name) => Recipe(
  id: id,
  name: name,
  ingredients: const <RecipeIngredient>[
    RecipeIngredient(
      id: 'i1',
      name: 'Oats',
      amount: 50,
      calories: 120,
      protein: 10,
      carbs: 20,
      fats: 3,
      sodium: 1,
      amountType: 'grams',
    ),
  ],
  instructions: '',
  timestamp: 1,
);

CustomFood _food(String id, String name) => CustomFood(
  id: id,
  name: name,
  calories: 120,
  protein: 10,
  carbs: 20,
  fats: 3,
  sodium: 1,
  servingSizeGrams: 100,
);
