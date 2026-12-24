// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'ai_chat.dart';
import 'ai_config.dart';
import 'backup_secrets.dart';
import 'catalog_exercise.dart';
import 'custom_food.dart';
import 'day_summary.dart';
import 'food_entry.dart';
import 'json_helpers.dart';
import 'manual_lift.dart';
import 'progress_photo.dart';
import 'recipe.dart';
import 'routine.dart';
import 'session_draft.dart';
import 'user_settings.dart';
import 'weight_entry.dart';
import 'workout.dart';

/// What the backup needs from the AI settings: the model choice and routing,
/// never the keys. A backup can therefore be shared without leaking a secret.
class AiBackupSettings {
  const AiBackupSettings({
    this.geminiModel = AiConfig.defaultGeminiModel,
    this.groqModel = AiConfig.defaultGroqModel,
    this.webSearch = true,
    this.preferredProvider = '',
  });

  final String geminiModel;
  final String groqModel;
  final bool webSearch;
  final String preferredProvider;

  factory AiBackupSettings.fromJson(Map<String, dynamic> json) =>
      AiBackupSettings(
        geminiModel: AiConfig.normalizeGeminiModel(
          jStr(json['geminiModel'], AiConfig.defaultGeminiModel),
        ),
        groqModel: jStr(json['groqModel'], AiConfig.defaultGroqModel),
        webSearch: jBool(json['webSearch'], true),
        preferredProvider: jStr(json['preferredProvider']) == 'grok'
            ? 'groq'
            : jStr(json['preferredProvider']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'geminiModel': geminiModel,
    'groqModel': groqModel,
    'webSearch': webSearch,
    'preferredProvider': preferredProvider,
  };
}

/// Mirrors `interface AppBackup` in the web app, plus every personal field the
/// Flutter build added: recipes, day marks, the weekly routine, hand-logged
/// PRs, custom exercises, favourites, the session in progress, AI chats, AI
/// preferences and the theme.
class AppBackup {
  const AppBackup({
    this.version = currentVersion,
    required this.timestamp,
    required this.settings,
    required this.logs,
    required this.customFoods,
    required this.workoutSplit,
    required this.workoutLogs,
    required this.weightEntries,
    required this.progressPhotos,
    this.recipes = const <Recipe>[],
    this.daySummaries = const <DaySummary>[],
    this.dayCloseAnchor = '',
    this.dayMarks = const <String, String>{},
    this.routine = Routine.empty,
    this.manualLifts = const <ManualLift>[],
    this.customExercises = const <CatalogExercise>[],
    this.favouriteExercises = const <String>[],
    this.sessionDraft,
    this.aiChats = const <AiChat>[],
    this.aiSettings = const AiBackupSettings(),
    this.secrets = const BackupSecrets(),
    this.theme = 'light',
    this.hasAiSettings = true,
    this.hasTheme = true,
    this.appVersion = currentAppVersion,
    this.buildNumber = currentBuild,
    this.platform = '',
  });

  /// `1.1` adds AI preferences and the theme. A `1.0` file still restores with
  /// defaults for both. A newer minor or major version is refused by
  /// `BackupService.decode` instead of parsing by accident.
  static const String currentVersion = '1.1';
  static const String currentAppVersion = '1.2.2';
  static const String currentBuild = '5';

  final String version;
  final String timestamp;
  final UserSettings settings;
  final List<FoodEntry> logs;
  final List<CustomFood> customFoods;
  final WorkoutSplit workoutSplit;
  final List<WorkoutLog> workoutLogs;
  final List<WeightEntry> weightEntries;
  final List<ProgressPhoto> progressPhotos;
  final List<Recipe> recipes;

  /// App-written records for closed days. Older backups have none.
  final List<DaySummary> daySummaries;
  final String dayCloseAnchor;

  /// Day statuses marked on the Today page. Older backups have none.
  final Map<String, String> dayMarks;

  /// Which split day each weekday runs.
  final Routine routine;

  /// PRs logged by hand on the Ranks page.
  final List<ManualLift> manualLifts;

  /// The user's own exercises, with their demos and notes.
  final List<CatalogExercise> customExercises;

  /// Library ids the user starred.
  final List<String> favouriteExercises;

  /// The session in progress, when one exists.
  final SessionDraft? sessionDraft;

  /// GymFi AI conversations. API keys stay device-local and are never here.
  final List<AiChat> aiChats;

  /// Model, web search and provider routing. No keys.
  final AiBackupSettings aiSettings;

  /// Keys read from an optional `.env` inside a ZIP. This field is never
  /// written to `backup.json`; the exporter adds `.env` only when the user
  /// explicitly asks for it.
  final BackupSecrets secrets;

  /// `light`, `dark` or `system`.
  final String theme;

  /// False when an older or hand-edited file did not include the block. A
  /// missing block must not reset the device choice.
  final bool hasAiSettings;
  final bool hasTheme;

  /// Diagnostic only. Restore ignores these beyond showing them in support.
  final String appVersion;
  final String buildNumber;
  final String platform;

  factory AppBackup.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> settingsJson = jMap(json['settings']);
    final Map<String, dynamic> splitJson = jMap(json['workoutSplit']);
    final Map<String, dynamic> routineJson = jMap(json['routine']);
    final Map<String, dynamic> draftJson = jMap(json['sessionDraft']);
    final Object? favourites = json['favouriteExercises'];
    return AppBackup(
      version: jStr(json['version'], currentVersion),
      timestamp: jStr(json['timestamp']),
      settings: settingsJson.isEmpty
          ? const UserSettings()
          : UserSettings.fromJson(settingsJson),
      logs: jMapList(json['logs'])
          .map(FoodEntry.fromJson)
          .toList(growable: false),
      customFoods: jMapList(json['customFoods'])
          .map(CustomFood.fromJson)
          .toList(growable: false),
      workoutSplit: splitJson.isEmpty
          ? WorkoutSplit.initial
          : WorkoutSplit.fromJson(splitJson),
      workoutLogs: jMapList(json['workoutLogs'])
          .map(WorkoutLog.fromJson)
          .toList(growable: false),
      weightEntries: jMapList(json['weightEntries'])
          .map(WeightEntry.fromJson)
          .toList(growable: false),
      progressPhotos: jMapList(json['progressPhotos'])
          .map(ProgressPhoto.fromJson)
          .toList(growable: false),
      recipes: jMapList(json['recipes'])
          .map(Recipe.fromJson)
          .toList(growable: false),
      daySummaries: jMapList(json['daySummaries'])
          .map(DaySummary.fromJson)
          .toList(growable: false),
      dayCloseAnchor: jStr(json['dayCloseAnchor']),
      dayMarks: <String, String>{
        for (final MapEntry<String, dynamic> entry in jMap(
          json['dayMarks'],
        ).entries)
          entry.key: jStr(entry.value),
      },
      routine: routineJson.isEmpty
          ? Routine.empty
          : Routine.fromJson(routineJson),
      manualLifts: jMapList(json['manualLifts'])
          .map(ManualLift.fromJson)
          .toList(growable: false),
      customExercises: jMapList(json['customExercises'])
          .map(CatalogExercise.fromJson)
          .toList(growable: false),
      favouriteExercises: favourites is List
          ? favourites.whereType<String>().toList(growable: false)
          : const <String>[],
      sessionDraft: draftJson.isEmpty ? null : SessionDraft.fromJson(draftJson),
      aiChats: jMapList(json['aiChats'])
          .map(AiChat.fromJson)
          .toList(growable: false),
      aiSettings: AiBackupSettings.fromJson(jMap(json['aiSettings'])),
      // A plain JSON backup can never supply keys, even if a hand-edited file
      // adds a `secrets` or `apiKeys` object.
      secrets: const BackupSecrets(),
      theme: jStr(json['theme'], 'light'),
      hasAiSettings: json['aiSettings'] is Map,
      hasTheme: json['theme'] is String,
      appVersion: jStr(json['appVersion'], currentAppVersion),
      buildNumber: jStr(json['buildNumber'], currentBuild),
      platform: jStr(json['platform']),
    );
  }

  /// Rewrites every media reference (profile photo, banner, progress photos and
  /// exercise demos) with [map]. A ZIP export uses this to replace data URLs
  /// with `media/...` paths; a ZIP import uses it in the other direction.
  AppBackup mapMedia(String Function(String ref) map) => AppBackup(
    version: version,
    timestamp: timestamp,
    settings: settings.copyWith(
      photo: map(settings.photo),
      banner: map(settings.banner),
    ),
    logs: <FoodEntry>[
      for (final FoodEntry entry in logs)
        FoodEntry(
          id: entry.id,
          name: entry.name,
          calories: entry.calories,
          protein: entry.protein,
          carbs: entry.carbs,
          fats: entry.fats,
          sodium: entry.sodium,
          amount: entry.amount,
          amountType: entry.amountType,
          timestamp: entry.timestamp,
        ),
    ],
    customFoods: customFoods,
    workoutSplit: _mapSplit(workoutSplit, map),
    workoutLogs: <WorkoutLog>[
      for (final WorkoutLog log in workoutLogs)
        WorkoutLog(
          id: log.id,
          date: log.date,
          dayId: log.dayId,
          dayTitle: log.dayTitle,
          exercises: _mapExercises(log.exercises, map),
        ),
    ],
    weightEntries: weightEntries,
    progressPhotos: <ProgressPhoto>[
      for (final ProgressPhoto photo in progressPhotos)
        photo.copyWith(imageUrl: map(photo.imageUrl)),
    ],
    recipes: recipes,
    daySummaries: daySummaries,
    dayCloseAnchor: dayCloseAnchor,
    dayMarks: dayMarks,
    routine: routine,
    manualLifts: manualLifts,
    customExercises: <CatalogExercise>[
      for (final CatalogExercise exercise in customExercises)
        exercise.copyWith(demo: map(exercise.demo)),
    ],
    favouriteExercises: favouriteExercises,
    sessionDraft: sessionDraft,
    aiChats: aiChats,
    aiSettings: aiSettings,
    secrets: secrets,
    theme: theme,
    hasAiSettings: hasAiSettings,
    hasTheme: hasTheme,
    appVersion: appVersion,
    buildNumber: buildNumber,
    platform: platform,
  );

  /// Returns a copy with every image and video reference removed. The records
  /// stay (progress photos keep their dates and notes), but no media is
  /// written to the ZIP.
  AppBackup withoutMedia() => mapMedia((String _) => '');

  static WorkoutSplit _mapSplit(
    WorkoutSplit split,
    String Function(String ref) map,
  ) => split.copyWith(
    days: <WorkoutDay>[
      for (final WorkoutDay day in split.days)
        day.copyWith(exercises: _mapExercises(day.exercises, map)),
    ],
  );

  static List<Exercise> _mapExercises(
    List<Exercise> exercises,
    String Function(String ref) map,
  ) => <Exercise>[
    for (final Exercise exercise in exercises)
      exercise.copyWith(demo: map(exercise.demo)),
  ];

  /// Attaches keys read from a ZIP `.env`. Kept out of JSON on purpose.
  AppBackup withSecrets(BackupSecrets value) => AppBackup(
    version: version,
    timestamp: timestamp,
    settings: settings,
    logs: logs,
    customFoods: customFoods,
    workoutSplit: workoutSplit,
    workoutLogs: workoutLogs,
    weightEntries: weightEntries,
    progressPhotos: progressPhotos,
    recipes: recipes,
    daySummaries: daySummaries,
    dayCloseAnchor: dayCloseAnchor,
    dayMarks: dayMarks,
    routine: routine,
    manualLifts: manualLifts,
    customExercises: customExercises,
    favouriteExercises: favouriteExercises,
    sessionDraft: sessionDraft,
    aiChats: aiChats,
    aiSettings: aiSettings,
    secrets: value,
    theme: theme,
    hasAiSettings: hasAiSettings,
    hasTheme: hasTheme,
    appVersion: appVersion,
    buildNumber: buildNumber,
    platform: platform,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'version': version,
    'appVersion': appVersion,
    'buildNumber': buildNumber,
    'platform': platform,
    'timestamp': timestamp,
    'counts': <String, int>{
      'logs': logs.length,
      'customFoods': customFoods.length,
      'workoutLogs': workoutLogs.length,
      'weightEntries': weightEntries.length,
      'progressPhotos': progressPhotos.length,
      'recipes': recipes.length,
      'daySummaries': daySummaries.length,
      'manualLifts': manualLifts.length,
      'customExercises': customExercises.length,
      'aiChats': aiChats.length,
    },
    'settings': settings.toJson(),
    'logs': logs.map((FoodEntry e) => e.toJson()).toList(growable: false),
    'customFoods': customFoods
        .map((CustomFood f) => f.toJson())
        .toList(growable: false),
    'workoutSplit': workoutSplit.toJson(),
    'workoutLogs': workoutLogs
        .map((WorkoutLog l) => l.toJson())
        .toList(growable: false),
    'weightEntries': weightEntries
        .map((WeightEntry e) => e.toJson())
        .toList(growable: false),
    'progressPhotos': progressPhotos
        .map((ProgressPhoto p) => p.toJson())
        .toList(growable: false),
    'recipes': recipes.map((Recipe r) => r.toJson()).toList(growable: false),
    'daySummaries': daySummaries
        .map((DaySummary s) => s.toJson())
        .toList(growable: false),
    'dayCloseAnchor': dayCloseAnchor,
    'dayMarks': dayMarks,
    'routine': routine.toJson(),
    'manualLifts': manualLifts
        .map((ManualLift l) => l.toJson())
        .toList(growable: false),
    'customExercises': customExercises
        .map((CatalogExercise e) => e.toJson())
        .toList(growable: false),
    'favouriteExercises': favouriteExercises,
    if (sessionDraft != null) 'sessionDraft': sessionDraft!.toJson(),
    'aiChats': aiChats
        .map((AiChat chat) => chat.toJson())
        .toList(growable: false),
    'aiSettings': aiSettings.toJson(),
    'theme': theme,
  };
}
