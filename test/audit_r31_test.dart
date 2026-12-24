// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/models/ai_chat.dart';
import 'package:gymfi_flutter/models/app_backup.dart';
import 'package:gymfi_flutter/models/catalog_exercise.dart';
import 'package:gymfi_flutter/models/custom_food.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/food_result.dart';
import 'package:gymfi_flutter/models/progress_photo.dart';
import 'package:gymfi_flutter/models/user_settings.dart';
import 'package:gymfi_flutter/models/weight_entry.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/screens/data_screen.dart';
import 'package:gymfi_flutter/sheets/search_sheet.dart';
import 'package:gymfi_flutter/services/backup_service.dart';
import 'package:gymfi_flutter/services/key_vault.dart';
import 'package:gymfi_flutter/services/photo_store.dart';
import 'package:gymfi_flutter/services/storage_service.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/theme/app_theme.dart';
import 'package:gymfi_flutter/widgets/common.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final String _photo =
    'data:image/jpeg;base64,${base64Encode(utf8.encode('PHOTO'))}';
final String _banner =
    'data:image/png;base64,${base64Encode(utf8.encode('BANNER'))}';
final String _progress =
    'data:image/png;base64,${base64Encode(utf8.encode('PROGRESS'))}';
final String _demo =
    'data:video/mp4;base64,${base64Encode(utf8.encode('DEMO'))}';

AppBackup _backup() => AppBackup(
  timestamp: '2026-12-12T10:00:00.000',
  settings: UserSettings(
    name: 'Ardit',
    photo: _photo,
    banner: _banner,
    handle: 'ardit',
    badge: 'gold',
    unitSystem: 'lb',
    sex: 'male',
    age: 31,
    heightCm: 181,
    weightKg: 80,
    weeklyGoal: 4,
    goal: 'build',
    onboardingComplete: true,
    heatTone: 'blue',
    photosCollapsed: true,
    dailyCalories: 2700,
    dailyProtein: 170,
    routineConfigured: true,
  ),
  logs: <FoodEntry>[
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
  ],
  customFoods: const <CustomFood>[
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
  ],
  workoutSplit: WorkoutSplit(
    name: 'Test split',
    isConfigured: true,
    days: <WorkoutDay>[
      WorkoutDay(
        id: 'd1',
        title: 'Push Day',
        note: 'Slow down',
        exercises: <Exercise>[
          Exercise(
            id: 'e1',
            name: 'Bench',
            sets: 3,
            reps: '8',
            weight: 60,
            unit: 'kg',
            demo: _demo,
            note: 'Elbows in',
          ),
        ],
      ),
    ],
  ),
  workoutLogs: <WorkoutLog>[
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
          demo: _demo,
          performedSets: const <PerformedSet>[
            PerformedSet(weight: 60, reps: 8),
          ],
        ),
      ],
    ),
  ],
  weightEntries: const <WeightEntry>[
    WeightEntry(id: 'w1', date: '2026-12-01', weight: 80, unit: 'kg'),
  ],
  progressPhotos: <ProgressPhoto>[
    ProgressPhoto(
      id: 'p1',
      date: '2026-12-01',
      imageUrl: _progress,
      note: 'Front',
    ),
  ],
  customExercises: const <CatalogExercise>[
    CatalogExercise(
      id: 'custom-1',
      name: 'Landmine press',
      primary: 'chest',
      custom: true,
    ),
  ],
  aiChats: const <AiChat>[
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
  ],
);

AppBackup _plain() {
  final Map<String, dynamic> raw = _backup().toJson();
  (raw['settings'] as Map<String, dynamic>)
    ..['photo'] = ''
    ..['banner'] = '';
  raw['progressPhotos'] = <dynamic>[];
  raw['workoutSplit'] = <String, dynamic>{
    'name': 'Test split',
    'days': <dynamic>[],
    'isConfigured': false,
  };
  raw['workoutLogs'] = <dynamic>[];
  raw['customExercises'] = <dynamic>[];
  raw['aiChats'] = <dynamic>[];
  return AppBackup.fromJson(raw);
}

class _DataPhotoStore extends PhotoStore {
  const _DataPhotoStore();

  @override
  Future<String> toDataUrl(String ref) async => ref;

  @override
  Future<String> fromDataUrl(String dataUrl) async => dataUrl;

  @override
  Future<void> delete(String ref) async {}
}

void main() {
  test('a ZIP backup has a JSON file and a media folder', () {
    const BackupService service = BackupService();
    final Uint8List zip = service.encodeArchive(_backup());
    expect(service.isArchive(zip), isTrue);
    final Archive archive = ZipDecoder().decodeBytes(zip, verify: true);
    expect(archive.findFile(BackupService.jsonEntry), isNotNull);
    expect(archive.findFile(BackupService.checksumEntry), isNotNull);
    final Iterable<String> media = archive.files
        .map((ArchiveFile file) => file.name)
        .where((String name) => name.startsWith(BackupService.mediaPrefix));
    expect(media, isNotEmpty);
    expect(media.any((String name) => name.endsWith('.jpg')), isTrue);
    expect(media.any((String name) => name.endsWith('.png')), isTrue);
    expect(media.any((String name) => name.endsWith('.mp4')), isTrue);
  });

  test('a saved vault food keeps the chosen portion', () {
    const FoodResult food = FoodResult(
      name: 'Milk',
      caloriesPer100g: 50,
      proteinPer100g: 3,
      carbsPer100g: 5,
      fatsPer100g: 2,
      sodiumPer100g: 40,
      measures: <FoodMeasure>[
        FoodMeasure(label: 'cup', gramWeight: 244),
        FoodMeasure(label: '100g', gramWeight: 100),
      ],
      source: 'USDA',
    );
    final CustomFood saved = customFoodFromResult(
      food,
      id: 'milk',
      measure: food.measures.first,
      quantity: 1,
    );
    expect(saved.servingSizeGrams, 244);
    expect(saved.servingUnitName, 'cup');
    expect(saved.calories, 50);
  });

  test('the backup JSON has no embedded images', () {
    const BackupService service = BackupService();
    final Uint8List zip = service.encodeArchive(_backup());
    final Archive archive = ZipDecoder().decodeBytes(zip);
    final String json = utf8.decode(
      archive.findFile(BackupService.jsonEntry)!.readBytes()!,
    );
    expect(json.contains('data:'), isFalse);
    expect(json.contains(BackupService.mediaPrefix), isTrue);
    expect(json.contains(base64Encode(utf8.encode('PHOTO'))), isFalse);
  });

  test('a ZIP round-trip keeps every personal field', () {
    const BackupService service = BackupService();
    final AppBackup decoded = service.decodeArchive(
      service.encodeArchive(_backup()),
    );
    expect(decoded.appVersion, AppBackup.currentAppVersion);
    expect(decoded.buildNumber, AppBackup.currentBuild);
    expect(decoded.settings.name, 'Ardit');
    expect(decoded.settings.photo, _photo);
    expect(decoded.settings.banner, _banner);
    expect(decoded.settings.handle, 'ardit');
    expect(decoded.settings.dailyCalories, 2700);
    expect(decoded.logs.single.timestamp, 1765000000000);
    expect(decoded.workoutSplit.days.single.note, 'Slow down');
    expect(decoded.workoutSplit.days.single.exercises.single.demo, _demo);
    expect(decoded.workoutLogs.single.exercises.single.demo, _demo);
    expect(decoded.weightEntries.single.weight, 80);
    expect(decoded.progressPhotos.single.imageUrl, _progress);
    expect(decoded.progressPhotos.single.note, 'Front');
    expect(decoded.aiChats.single.messages.single.text, 'How is my bench?');
  });

  test('a ZIP backup written to a real file imports intact', () async {
    final Directory folder = await Directory.systemTemp.createTemp(
      'gymfi-backup-',
    );
    addTearDown(() => folder.delete(recursive: true));
    const BackupService service = BackupService();
    final File file = File(
      '${folder.path}${Platform.pathSeparator}gymfi-backup.zip',
    );
    await file.writeAsBytes(service.encodeArchive(_backup()), flush: true);
    final Uint8List fromDisk = await file.readAsBytes();

    expect(fromDisk.length, greaterThan(100));
    expect(service.isArchive(fromDisk), isTrue);
    final Archive archive = ZipDecoder().decodeBytes(fromDisk, verify: true);
    expect(archive.findFile(BackupService.jsonEntry), isNotNull);
    expect(archive.findFile(BackupService.checksumEntry), isNotNull);

    final AppBackup decoded = service.decodeArchive(fromDisk);
    expect(decoded.settings.name, 'Ardit');
    expect(decoded.settings.photo, _photo);
    expect(decoded.settings.banner, _banner);
    expect(decoded.settings.unitSystem, 'lb');
    expect(decoded.logs.single.name, 'Oats');
    expect(decoded.logs.single.calories, 150);
    expect(decoded.customFoods.single.name, 'My shake');
    expect(decoded.customFoods.single.servingUnitName, 'scoop');
    expect(decoded.workoutSplit.days.single.note, 'Slow down');
    expect(
      decoded.workoutLogs.single.exercises.single.performedSets.single.weight,
      60,
    );
    expect(decoded.progressPhotos.single.imageUrl, _progress);
    expect(decoded.customExercises.single.id, 'custom-1');
    expect(decoded.aiChats.single.messages.single.text, 'How is my bench?');
  });

  test('a ZIP backup file on disk restores into a fresh app state', () async {
    final Directory folder = await Directory.systemTemp.createTemp(
      'gymfi-restore-',
    );
    addTearDown(() => folder.delete(recursive: true));
    const BackupService service = BackupService();
    final File file = File(
      '${folder.path}${Platform.pathSeparator}gymfi-backup.zip',
    );
    await file.writeAsBytes(service.encodeArchive(_backup()), flush: true);
    final Uint8List fromDisk = await file.readAsBytes();
    final AppBackup decoded = service.decodeArchive(fromDisk);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = AppState(
      await StorageService.open(),
      const _DataPhotoStore(),
      MemoryKeyVault(),
    );
    expect(await state.restore(decoded, keepSnapshot: false), isTrue);
    expect(state.settings.name, 'Ardit');
    expect(state.settings.photo, _photo);
    expect(state.settings.banner, _banner);
    expect(state.settings.unitSystem, 'lb');
    expect(state.logs.single.name, 'Oats');
    expect(state.logs.single.timestamp, 1765000000000);
    expect(state.customFoods.single.name, 'My shake');
    expect(state.workoutSplit.days.single.note, 'Slow down');
    expect(
      state.workoutLogs.single.exercises.single.performedSets.single.weight,
      60,
    );
    expect(state.progressPhotos.single.imageUrl, _progress);
    expect(state.customExercises.single.id, 'custom-1');
    expect(state.aiChats.single.messages.single.text, 'How is my bench?');
  });

  test('an old JSON backup file imports intact', () async {
    final Directory folder = await Directory.systemTemp.createTemp(
      'gymfi-json-',
    );
    addTearDown(() => folder.delete(recursive: true));
    const BackupService service = BackupService();
    final File file = File(
      '${folder.path}${Platform.pathSeparator}gymfi-backup.json',
    );
    await file.writeAsString(service.encode(_backup()), flush: true);
    final String fromDisk = await file.readAsString();

    final AppBackup decoded = service.decode(fromDisk);
    expect(decoded.settings.photo, _photo);
    expect(decoded.logs.single.name, 'Oats');
    expect(decoded.workoutSplit.days.single.exercises.single.name, 'Bench');
  });

  test('a damaged ZIP is rejected', () {
    const BackupService service = BackupService();
    final Uint8List zip = service.encodeArchive(_backup());
    final Archive archive = ZipDecoder().decodeBytes(zip);
    final String media = archive.files
        .map((ArchiveFile file) => file.name)
        .firstWhere(
          (String name) => name.startsWith(BackupService.mediaPrefix),
        );
    final Archive damaged = Archive();
    for (final ArchiveFile file in archive.files) {
      if (file.name != media) damaged.addFile(file);
    }
    expect(
      () => service.decodeArchive(ZipEncoder().encodeBytes(damaged)),
      throwsFormatException,
    );
  });

  test('an old JSON backup still imports', () {
    const BackupService service = BackupService();
    final AppBackup decoded = service.decode(service.encode(_backup()));
    expect(decoded.settings.photo, _photo);
    expect(decoded.logs.single.name, 'Oats');
  });

  test('every AI chat can be cleared at once', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap(vault: MemoryKeyVault());
    state.aiChats = const <AiChat>[
      AiChat(
        id: 'a',
        title: 'One',
        createdAt: 1,
        updatedAt: 2,
        messages: <AiChatMessage>[],
      ),
      AiChat(
        id: 'b',
        title: 'Two',
        createdAt: 3,
        updatedAt: 4,
        messages: <AiChatMessage>[],
      ),
    ];
    state.clearAiChats();
    expect(state.aiChats, isEmpty);
  });

  test('a no-undo marker hides an older restore snapshot', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      StorageService.kPreRestore: jsonEncode(_plain().toJson()),
      StorageService.kPreRestoreMarker: 'none',
    });
    final AppState state = await AppState.bootstrap(vault: MemoryKeyVault());
    expect(state.hasPreRestore, isFalse);
  });

  test('a counted backup with a missing collection is rejected', () {
    final Map<String, dynamic> raw = _backup().toJson()..remove('logs');
    expect(
      () => const BackupService().decode(jsonEncode(raw)),
      throwsFormatException,
    );
  });

  test('a negative calorie and an invalid date are rejected', () {
    final Map<String, dynamic> negative = _backup().toJson();
    ((negative['logs'] as List<dynamic>).first
            as Map<String, dynamic>)['calories'] =
        -1;
    expect(
      () => const BackupService().decode(jsonEncode(negative)),
      throwsFormatException,
    );

    final Map<String, dynamic> badDate = _backup().toJson();
    ((badDate['weightEntries'] as List<dynamic>).first
            as Map<String, dynamic>)['date'] =
        '9999-99-99';
    expect(
      () => const BackupService().decode(jsonEncode(badDate)),
      throwsFormatException,
    );
  });

  test('duplicate ids are rejected', () {
    final Map<String, dynamic> raw = _backup().toJson();
    final List<dynamic> photos = List<dynamic>.from(
      raw['progressPhotos'] as List<dynamic>,
    );
    photos.add(Map<String, dynamic>.from(photos.first as Map<String, dynamic>));
    raw['progressPhotos'] = photos;
    expect(
      () => const BackupService().decode(jsonEncode(raw)),
      throwsFormatException,
    );
  });

  test(
    'a 1.1 backup with missing blocks keeps the device theme and AI model',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppState state = await AppState.bootstrap(vault: MemoryKeyVault());
      state.setThemeMode(ThemeMode.dark);
      state.saveAiConfig(state.aiConfig.copyWith(geminiModel: 'device-model'));
      final Map<String, dynamic> raw = _plain().toJson()
        ..remove('theme')
        ..remove('aiSettings');
      final AppBackup missing = AppBackup.fromJson(raw);
      expect(missing.hasTheme, isFalse);
      expect(missing.hasAiSettings, isFalse);
      expect(await state.restore(missing, keepSnapshot: false), isTrue);
      expect(state.theme.value, ThemeMode.dark);
      expect(state.aiConfig.geminiModel, 'device-model');
    },
  );

  test('a real vault survives a ZIP export and restore', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = AppState(
      await StorageService.open(),
      const _DataPhotoStore(),
      MemoryKeyVault(),
    );
    await state.load();
    state.settings = UserSettings(
      name: 'Ardit',
      photo: _photo,
      banner: _banner,
      onboardingComplete: true,
    );
    state.logs = <FoodEntry>[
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
    state.workoutSplit = WorkoutSplit(
      name: 'Test split',
      isConfigured: true,
      days: <WorkoutDay>[
        WorkoutDay(
          id: 'd1',
          title: 'Push',
          exercises: <Exercise>[
            Exercise(
              id: 'e1',
              name: 'Bench',
              sets: 3,
              reps: '8',
              weight: 60,
              unit: 'kg',
              demo: _demo,
            ),
          ],
        ),
      ],
    );
    state.progressPhotos = <ProgressPhoto>[
      ProgressPhoto(id: 'p1', date: '2026-12-01', imageUrl: _progress),
    ];
    state.customExercises = const <CatalogExercise>[];
    state.aiChats = const <AiChat>[
      AiChat(
        id: 'c1',
        title: 'Bench',
        createdAt: 1,
        updatedAt: 2,
        messages: <AiChatMessage>[
          AiChatMessage(id: 'm1', role: 'user', text: 'Hello', timestamp: 3),
        ],
      ),
    ];

    const BackupService service = BackupService();
    final Uint8List zip = service.encodeArchive(await state.buildBackup());
    final AppBackup decoded = service.decodeArchive(zip);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState second = AppState(
      await StorageService.open(),
      const _DataPhotoStore(),
      MemoryKeyVault(),
    );
    await second.load();
    expect(await second.restore(decoded, keepSnapshot: false), isTrue);
    expect(second.settings.photo, _photo);
    expect(second.settings.banner, _banner);
    expect(second.logs.single.name, 'Oats');
    expect(second.workoutSplit.days.single.exercises.single.demo, _demo);
    expect(second.progressPhotos.single.imageUrl, _progress);
    expect(second.aiChats.single.messages.single.text, 'Hello');
  });

  testWidgets('Data asks before a restore replaces the vault', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap(vault: MemoryKeyVault());
    state.saveSettings(
      state.settings.copyWith(name: 'Before', onboardingComplete: true),
    );
    final AppBackup simple = _plain();
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: DataScreen(pickBackup: () async => simple),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('settings-restore')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey<String>('data-replace')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('data-replace')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.byKey(const ValueKey<String>('confirm-sheet-ok')),
      findsOneWidget,
    );
    final TextButton cancel = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'CANCEL'),
    );
    cancel.onPressed!();
    await tester.pump(const Duration(seconds: 1));
    expect(state.logs, isEmpty);

    await tester.tap(find.byKey(const ValueKey<String>('settings-restore')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey<String>('data-replace')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final PrimaryButton confirm = tester.widget<PrimaryButton>(
      find.byKey(const ValueKey<String>('confirm-sheet-ok')),
    );
    confirm.onPressed!();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(state.logs.single.name, 'Oats');
  });

  testWidgets('Data and onboarding speak ZIP and JSON', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = await AppState.bootstrap(vault: MemoryKeyVault());
    state.saveSettings(
      state.settings.copyWith(name: 'Ardit', onboardingComplete: true),
    );
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.light),
          home: const DataScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('ZIP'), findsWidgets);
    expect(find.textContaining('OPTIONAL .ENV'), findsOneWidget);
    expect(find.textContaining('ZIP OR JSON'), findsOneWidget);
  });
}
