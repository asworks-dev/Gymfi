// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';

import '../models/ai_chat.dart';
import '../models/app_backup.dart';
import '../models/catalog_exercise.dart';
import '../models/custom_food.dart';
import '../models/day_summary.dart';
import '../models/food_entry.dart';
import '../models/manual_lift.dart';
import '../models/progress_photo.dart';
import '../models/recipe.dart';
import '../models/weight_entry.dart';
import '../models/workout.dart';

/// The result of putting two vaults together. [added] counts only records that
/// were new; records already on the device are skipped by id or by their normal
/// unique key (a date, a weigh-in or a session).
class BackupMergeResult {
  const BackupMergeResult({
    required this.backup,
    required this.added,
    required this.addedByKind,
  });

  final AppBackup backup;
  final int added;
  final Map<String, int> addedByKind;

  bool get hasNewData => added > 0;
}

/// Merges [incoming] into [current] without letting either vault overwrite the
/// other's personal choices.
///
/// The current profile, split, routine, theme and AI preferences stay. The
/// other vault contributes diary entries, workouts, weights, photos, recipes,
/// Vault foods, custom exercises, manual PRs, day marks and AI chats. Repeating
/// an import is safe: matching ids and dates are skipped. If an id is reused
/// for different content, the imported copy gets a fresh id.
BackupMergeResult mergeBackups({
  required AppBackup current,
  required AppBackup incoming,
  required String Function() newId,
  DateTime? now,
}) {
  final Map<String, int> addedByKind = <String, int>{};
  final Set<String> usedIds = <String>{
    for (final FoodEntry entry in current.logs) entry.id,
    for (final CustomFood food in current.customFoods) food.id,
    for (final WorkoutLog log in current.workoutLogs) log.id,
    for (final WeightEntry entry in current.weightEntries) entry.id,
    for (final ProgressPhoto photo in current.progressPhotos) photo.id,
    for (final Recipe recipe in current.recipes) recipe.id,
    for (final ManualLift lift in current.manualLifts) lift.id,
    for (final CatalogExercise exercise in current.customExercises) exercise.id,
    for (final AiChat chat in current.aiChats) chat.id,
  };

  String freshId() {
    String id = newId();
    while (id.isEmpty || usedIds.contains(id)) {
      id = newId();
    }
    usedIds.add(id);
    return id;
  }

  List<T> mergeById<T>({
    required String kind,
    required List<T> existing,
    required List<T> incomingItems,
    required String Function(T item) idOf,
    required String Function(T item) fingerprintOf,
    required T Function(T item, String id) withId,
  }) {
    final List<T> result = existing.toList(growable: true);
    final Map<String, T> byId = <String, T>{
      for (final T item in existing) idOf(item): item,
    };
    int added = 0;
    for (final T item in incomingItems) {
      final T? found = byId[idOf(item)];
      if (found != null) {
        if (fingerprintOf(found) == fingerprintOf(item)) continue;
        final T copy = withId(item, freshId());
        result.add(copy);
        byId[idOf(copy)] = copy;
      } else {
        result.add(item);
        byId[idOf(item)] = item;
        usedIds.add(idOf(item));
      }
      added++;
    }
    if (added > 0) addedByKind[kind] = added;
    return result;
  }

  final List<FoodEntry> logs = mergeById<FoodEntry>(
    kind: 'meals',
    existing: current.logs,
    incomingItems: incoming.logs,
    idOf: (FoodEntry item) => item.id,
    fingerprintOf: (FoodEntry item) => jsonEncode(item.toJson()),
    withId: (FoodEntry item, String id) => FoodEntry(
      id: id,
      name: item.name,
      calories: item.calories,
      protein: item.protein,
      carbs: item.carbs,
      fats: item.fats,
      sodium: item.sodium,
      amount: item.amount,
      amountType: item.amountType,
      timestamp: item.timestamp,
    ),
  );

  final List<CustomFood> customFoods = mergeById<CustomFood>(
    kind: 'vault foods',
    existing: current.customFoods,
    incomingItems: incoming.customFoods,
    idOf: (CustomFood item) => item.id,
    fingerprintOf: (CustomFood item) => jsonEncode(item.toJson()),
    withId: (CustomFood item, String id) => CustomFood(
      id: id,
      name: item.name,
      calories: item.calories,
      protein: item.protein,
      carbs: item.carbs,
      fats: item.fats,
      sodium: item.sodium,
      servingSizeGrams: item.servingSizeGrams,
      servingUnitName: item.servingUnitName,
    ),
  );

  // A date is the normal unique key for a weigh-in. Keep the current value if
  // the imported vault has a different number for the same day.
  final Set<String> weightDates = <String>{
    for (final WeightEntry entry in current.weightEntries) entry.date,
  };
  final List<WeightEntry> weightEntries = current.weightEntries.toList();
  int addedWeights = 0;
  for (final WeightEntry entry in incoming.weightEntries) {
    if (weightDates.contains(entry.date)) continue;
    WeightEntry copy = entry;
    if (usedIds.contains(entry.id)) {
      copy = WeightEntry(
        id: freshId(),
        date: entry.date,
        weight: entry.weight,
        unit: entry.unit,
      );
    } else {
      usedIds.add(entry.id);
    }
    weightEntries.add(copy);
    weightDates.add(copy.date);
    addedWeights++;
  }
  if (addedWeights > 0) addedByKind['weigh-ins'] = addedWeights;

  // The same session (date + split day) must not appear twice. Another session
  // on the same day with a different split day is still valid.
  final Set<String> sessionKeys = <String>{
    for (final WorkoutLog log in current.workoutLogs) '${log.date}|${log.dayId}',
  };
  final List<WorkoutLog> workoutLogs = current.workoutLogs.toList();
  int addedWorkouts = 0;
  for (final WorkoutLog log in incoming.workoutLogs) {
    if (sessionKeys.contains('${log.date}|${log.dayId}')) continue;
    WorkoutLog copy = log;
    if (usedIds.contains(log.id)) {
      copy = WorkoutLog(
        id: freshId(),
        date: log.date,
        dayId: log.dayId,
        dayTitle: log.dayTitle,
        exercises: log.exercises,
      );
    } else {
      usedIds.add(log.id);
    }
    workoutLogs.add(copy);
    sessionKeys.add('${copy.date}|${copy.dayId}');
    addedWorkouts++;
  }
  if (addedWorkouts > 0) addedByKind['workouts'] = addedWorkouts;

  final List<ProgressPhoto> progressPhotos = mergeById<ProgressPhoto>(
    kind: 'progress photos',
    existing: current.progressPhotos,
    incomingItems: incoming.progressPhotos,
    idOf: (ProgressPhoto item) => item.id,
    fingerprintOf: (ProgressPhoto item) => jsonEncode(item.toJson()),
    withId: (ProgressPhoto item, String id) => ProgressPhoto(
      id: id,
      date: item.date,
      imageUrl: item.imageUrl,
      note: item.note,
    ),
  );

  final List<Recipe> recipes = mergeById<Recipe>(
    kind: 'recipes',
    existing: current.recipes,
    incomingItems: incoming.recipes,
    idOf: (Recipe item) => item.id,
    fingerprintOf: (Recipe item) => jsonEncode(item.toJson()),
    withId: (Recipe item, String id) => Recipe(
      id: id,
      name: item.name,
      ingredients: item.ingredients,
      instructions: item.instructions,
      timestamp: item.timestamp,
    ),
  );

  // A closed day is unique by date. Keep the current record when both vaults
  // closed the same day; the current device is the authority.
  final Set<String> summaryDates = <String>{
    for (final DaySummary summary in current.daySummaries) summary.date,
  };
  final List<DaySummary> daySummaries = current.daySummaries.toList();
  int addedSummaries = 0;
  for (final DaySummary summary in incoming.daySummaries) {
    if (summaryDates.contains(summary.date)) continue;
    daySummaries.add(summary);
    summaryDates.add(summary.date);
    addedSummaries++;
  }
  if (addedSummaries > 0) addedByKind['day summaries'] = addedSummaries;
  final String dayCloseAnchor = current.dayCloseAnchor.isNotEmpty
      ? current.dayCloseAnchor
      : incoming.dayCloseAnchor;

  final List<ManualLift> manualLifts = mergeById<ManualLift>(
    kind: 'manual PRs',
    existing: current.manualLifts,
    incomingItems: incoming.manualLifts,
    idOf: (ManualLift item) => item.id,
    fingerprintOf: (ManualLift item) => jsonEncode(item.toJson()),
    withId: (ManualLift item, String id) => ManualLift(
      id: id,
      liftId: item.liftId,
      weightKg: item.weightKg,
      reps: item.reps,
      date: item.date,
      exerciseName: item.exerciseName,
      muscleId: item.muscleId,
    ),
  );

  final List<CatalogExercise> customExercises = mergeById<CatalogExercise>(
    kind: 'custom exercises',
    existing: current.customExercises,
    incomingItems: incoming.customExercises,
    idOf: (CatalogExercise item) => item.id,
    fingerprintOf: (CatalogExercise item) => jsonEncode(item.toJson()),
    withId: (CatalogExercise item, String id) => CatalogExercise(
      id: id,
      name: item.name,
      primary: item.primary,
      secondary: item.secondary,
      equipment: item.equipment,
      difficulty: item.difficulty,
      art: item.art,
      mode: item.mode,
      steps: item.steps,
      demo: item.demo,
      custom: item.custom,
    ),
  );

  final List<AiChat> aiChats = mergeById<AiChat>(
    kind: 'AI chats',
    existing: current.aiChats,
    incomingItems: incoming.aiChats,
    idOf: (AiChat item) => item.id,
    fingerprintOf: (AiChat item) => jsonEncode(item.toJson()),
    withId: (AiChat item, String id) => AiChat(
      id: id,
      title: item.title,
      createdAt: item.createdAt,
      updatedAt: item.updatedAt,
      messages: item.messages,
    ),
  );

  final Map<String, String> dayMarks = <String, String>{
    ...incoming.dayMarks,
    ...current.dayMarks,
  };
  final int newDayMarks = dayMarks.length - current.dayMarks.length;
  if (newDayMarks > 0) addedByKind['day marks'] = newDayMarks;

  final Set<String> favourites = <String>{
    ...current.favouriteExercises,
    ...incoming.favouriteExercises,
  };
  final int newFavourites = favourites.length - current.favouriteExercises.length;
  if (newFavourites > 0) addedByKind['favourites'] = newFavourites;

  final int added = addedByKind.values.fold<int>(
    0,
    (int sum, int value) => sum + value,
  );

  return BackupMergeResult(
    added: added,
    addedByKind: addedByKind,
    backup: AppBackup(
      version: AppBackup.currentVersion,
      timestamp: (now ?? DateTime.now()).toIso8601String(),
      settings: current.settings,
      logs: logs,
      customFoods: customFoods,
      workoutSplit: current.workoutSplit,
      workoutLogs: workoutLogs,
      weightEntries: weightEntries,
      progressPhotos: progressPhotos,
      recipes: recipes,
      daySummaries: daySummaries,
      dayCloseAnchor: dayCloseAnchor,
      dayMarks: dayMarks,
      routine: current.routine,
      manualLifts: manualLifts,
      customExercises: customExercises,
      favouriteExercises: favourites.toList(growable: false),
      sessionDraft: current.sessionDraft,
      aiChats: aiChats,
      aiSettings: current.aiSettings,
      theme: current.theme,
      hasAiSettings: current.hasAiSettings,
      hasTheme: current.hasTheme,
      appVersion: AppBackup.currentAppVersion,
      buildNumber: AppBackup.currentBuild,
      platform: current.platform,
    ),
  );
}
