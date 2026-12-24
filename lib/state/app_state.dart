// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../models/ai_chat.dart';
import '../models/ai_config.dart';
import '../models/app_backup.dart';
import '../models/backup_secrets.dart';
import '../models/catalog_exercise.dart';
import '../models/custom_food.dart';
import '../models/day_summary.dart';
import '../models/food_entry.dart';
import '../models/food_keys.dart';
import '../models/goal_phase.dart';
import '../models/json_helpers.dart';
import '../models/manual_lift.dart';
import '../models/onboarding_draft.dart';
import '../models/progress_photo.dart';
import '../models/recipe.dart';
import '../models/routine.dart';
import '../models/session_draft.dart';
import '../models/user_settings.dart';
import '../models/weight_entry.dart';
import '../models/workout.dart';
import '../config/keys.dart';
import '../services/food_service.dart';
import '../services/key_vault.dart';
import '../services/photo_store.dart';
import '../services/storage_service.dart';
import '../util/backup_merge.dart';
import '../util/dates.dart';
import '../util/goal_phases.dart';
import '../util/units.dart';

/// Single source of truth for the whole app — the Flutter equivalent of the
/// web app's `useState` + localStorage effects. Every mutation notifies
/// listeners and schedules a debounced persist to the same `gymfi_*` keys.
class AppState extends ChangeNotifier {
  AppState(this._storage, [this._photos = const PhotoStore(), KeyVault? vault])
    : _vault = vault ?? MemoryKeyVault();

  final StorageService _storage;
  final PhotoStore _photos;
  final KeyVault _vault;
  final Uuid _uuid = Uuid();

  UserSettings settings = const UserSettings();

  /// Answers typed during setup. Kept outside `settings` so a draft can never
  /// make `isConfigured` true and skip the remaining questions.
  OnboardingDraft onboardingDraft = const OnboardingDraft();

  AiConfig aiConfig = const AiConfig();

  /// Saved GymFi AI conversations, newest first.
  List<AiChat> aiChats = <AiChat>[];

  /// JSON of the vault from before the last restore; empty when none exists.
  String _preRestoreJson = '';

  /// True after a restore stopped because the safety snapshot could not be
  /// written. The Data page can then ask to continue without one.
  bool restoreSnapshotFailed = false;

  /// `yyyy-MM-dd` of the last successful manual export.
  String lastBackupDate = '';
  FoodKeys foodKeys = const FoodKeys();
  List<FoodEntry> logs = <FoodEntry>[];
  List<Recipe> recipes = <Recipe>[];
  List<CustomFood> customFoods = <CustomFood>[];

  /// One frozen record per closed day, newest first.
  List<DaySummary> daySummaries = <DaySummary>[];

  /// `yyyy-MM-dd` of the first day this build started to close. Missed days
  /// after this date are written on the next open.
  String dayCloseAnchor = '';
  WorkoutSplit workoutSplit = WorkoutSplit.initial;
  List<WorkoutLog> workoutLogs = <WorkoutLog>[];

  /// `yyyy-MM-dd` → `trained`, `skip`, `sick`, `travel`, `injury` or `rest`.
  Map<String, String> dayMarks = <String, String>{};

  /// Which split day each weekday runs, with automatic rest days.
  Routine routine = Routine.empty;

  /// Library ids starred in the exercise picker.
  Set<String> favouriteExercises = <String>{};

  /// Exercises the user made, kept on top of the bundled library.
  List<CatalogExercise> customExercises = <CatalogExercise>[];

  /// Sets and checkpoints of the session in progress.
  SessionDraft? sessionDraft;
  List<WeightEntry> weightEntries = <WeightEntry>[];
  List<ProgressPhoto> progressPhotos = <ProgressPhoto>[];

  /// PRs logged on the Ranks page, outside a training session.
  List<ManualLift> manualLifts = <ManualLift>[];

  /// Kept as a separate notifier so theme changes do not rebuild the whole app.
  final ValueNotifier<ThemeMode> theme = ValueNotifier<ThemeMode>(
    ThemeMode.light,
  );

  /// A message for the shell when a write fails. Null means storage is healthy.
  final ValueNotifier<String?> storageError = ValueNotifier<String?>(null);

  /// How long the last full vault write took. Used by the save-speed check.
  int lastSaveMicros = 0;

  Timer? _persistTimer;
  Future<bool> _persistChain = Future<bool>.value(true);
  Completer<bool>? _persistWait;
  bool _disposed = false;

  PhotoStore get photos => _photos;
  Uuid get uuid => _uuid;

  static Future<AppState> bootstrap({KeyVault? vault}) async {
    final StorageService storage = await StorageService.open();
    final AppState state = AppState(storage, const PhotoStore(), vault);
    await state.load();
    return state;
  }

  Future<void> load() async {
    settings =
        _readObject(StorageService.kSettings, UserSettings.fromJson) ??
        const UserSettings();
    onboardingDraft =
        _readObject(
          StorageService.kOnboardingDraft,
          OnboardingDraft.fromJson,
        ) ??
        const OnboardingDraft();
    final AiConfig storedAi =
        _readObject(StorageService.kAi, AiConfig.fromJson) ?? const AiConfig();
    final String? vaultGemini = await _vault.read(VaultKeys.aiGemini);
    final String? vaultGroq = await _vault.read(VaultKeys.aiGroq);
    aiConfig = storedAi.copyWith(
      geminiKey: (vaultGemini ?? storedAi.geminiKey).trim(),
      groqKey: (vaultGroq ?? storedAi.groqKey).trim(),
    );
    // The xAI key from an earlier build is not a Groq key. Remove it rather
    // than leave a dead secret on the device.
    await _vault.delete(VaultKeys.aiGrokLegacy);
    // A build before the vault kept the keys in preferences. Move them once,
    // then remove the plain copy below. If the move fails, keep the plain copy
    // so the user does not lose the key; the next save tries the vault again.
    bool aiMigrated = true;
    if (vaultGemini == null && storedAi.geminiKey.trim().isNotEmpty) {
      aiMigrated = await _vault.write(
        VaultKeys.aiGemini,
        storedAi.geminiKey.trim(),
      );
    }
    if (vaultGroq == null && storedAi.groqKey.trim().isNotEmpty) {
      aiMigrated =
          await _vault.write(VaultKeys.aiGroq, storedAi.groqKey.trim()) &&
          aiMigrated;
    }
    aiChats = _readList(StorageService.kAiChats, AiChat.fromJson) ?? <AiChat>[];
    aiChats.sort((AiChat a, AiChat b) => b.updatedAt.compareTo(a.updatedAt));
    final FoodKeys storedFood =
        _readObject(StorageService.kFoodKeys, FoodKeys.fromJson) ??
        const FoodKeys();
    final String? vaultUsda = await _vault.read(VaultKeys.foodUsda);
    final String? vaultSpoonacular = await _vault.read(
      VaultKeys.foodSpoonacular,
    );
    foodKeys = FoodKeys(
      usda: (vaultUsda ?? storedFood.usda).trim(),
      spoonacular: (vaultSpoonacular ?? storedFood.spoonacular).trim(),
    );
    bool foodMigrated = true;
    if (vaultUsda == null && storedFood.usda.trim().isNotEmpty) {
      foodMigrated = await _vault.write(
        VaultKeys.foodUsda,
        storedFood.usda.trim(),
      );
    }
    if (vaultSpoonacular == null && storedFood.spoonacular.trim().isNotEmpty) {
      foodMigrated =
          await _vault.write(
            VaultKeys.foodSpoonacular,
            storedFood.spoonacular.trim(),
          ) &&
          foodMigrated;
    }
    AppKeys.applyFoodKeys(
      usda: foodKeys.usda,
      spoonacular: foodKeys.spoonacular,
    );
    logs = _readList(StorageService.kLogs, FoodEntry.fromJson) ?? <FoodEntry>[];
    _repairLogTimestamps();
    // A plain key copied by an older build is no longer needed. Keep it when
    // the secure write failed, because the plain copy is then the only one.
    if (aiMigrated) {
      await _storage.write(
        StorageService.kAi,
        jsonEncode(aiConfig.copyWith(geminiKey: '', groqKey: '').toJson()),
      );
    }
    if (foodMigrated) {
      await _storage.write(
        StorageService.kFoodKeys,
        jsonEncode(const FoodKeys().toJson()),
      );
    }
    recipes = _readList(StorageService.kRecipes, Recipe.fromJson) ?? <Recipe>[];
    customFoods =
        _readList(StorageService.kCustomFoods, CustomFood.fromJson) ??
        <CustomFood>[];
    daySummaries =
        _readList(StorageService.kDaySummaries, DaySummary.fromJson) ??
        <DaySummary>[];
    daySummaries.sort((DaySummary a, DaySummary b) => b.date.compareTo(a.date));
    final String storedAnchor =
        _storage.read(StorageService.kDayCloseStart) ?? '';
    if (DateTime.tryParse(storedAnchor) == null) {
      dayCloseAnchor = dateKeyOf(DateTime.now());
      await _storage.write(StorageService.kDayCloseStart, dayCloseAnchor);
    } else {
      dayCloseAnchor = storedAnchor;
      final int added = await closePastDays(save: false);
      if (added > 0) {
        await _storage.write(
          StorageService.kDaySummaries,
          jsonEncode(daySummaries.map((DaySummary s) => s.toJson()).toList()),
        );
      }
    }
    workoutSplit =
        _readObject(StorageService.kWorkoutSplit, WorkoutSplit.fromJson) ??
        WorkoutSplit.initial;
    workoutLogs =
        _readList(StorageService.kWorkoutLogs, WorkoutLog.fromJson) ??
        <WorkoutLog>[];
    dayMarks = _readStringMap(StorageService.kDayMarks);
    routine =
        _readObject(StorageService.kRoutine, Routine.fromJson) ?? Routine.empty;
    favouriteExercises = _readStringList(StorageService.kFavourites).toSet();
    customExercises =
        _readList(StorageService.kCustomExercises, CatalogExercise.fromJson) ??
        <CatalogExercise>[];
    sessionDraft = _readObject(
      StorageService.kSessionDraft,
      SessionDraft.fromJson,
    );
    // A split saved before routines existed runs one day per weekday, in order.
    if (!settings.routineConfigured &&
        !routine.isPlanned &&
        workoutSplit.isConfigured &&
        workoutSplit.days.isNotEmpty) {
      routine = Routine.fromDayIds(<String>[
        for (final WorkoutDay day in workoutSplit.days) day.id,
      ]);
    }
    weightEntries =
        _readList(StorageService.kWeightEntries, WeightEntry.fromJson) ??
        <WeightEntry>[];
    _syncBodyweightFromWeights();
    progressPhotos =
        _readList(StorageService.kProgressPhotos, ProgressPhoto.fromJson) ??
        <ProgressPhoto>[];
    manualLifts =
        _readList(StorageService.kManualLifts, ManualLift.fromJson) ??
        <ManualLift>[];
    theme.value = switch (_storage.read(StorageService.kTheme)) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    lastBackupDate = _storage.read(StorageService.kLastBackup) ?? '';
    final String? marker = _storage.read(StorageService.kPreRestoreMarker);
    _preRestoreJson = marker == 'none'
        ? ''
        : _storage.read(StorageService.kPreRestore) ?? '';
  }

  // ---------------------------------------------------------------------------
  // Derived values
  // ---------------------------------------------------------------------------

  List<FoodEntry> logsForDate(DateTime day) {
    final String key = dateKeyOf(day);
    return logs
        .where((FoodEntry entry) => dateKeyOf(entry.dateTime) == key)
        .toList(growable: false);
  }

  List<FoodEntry> entriesForDateKey(String key) => logs
      .where((FoodEntry entry) => dateKeyOf(entry.dateTime) == key)
      .toList(growable: false);

  DaySummary? summaryForDateKey(String key) {
    for (final DaySummary summary in daySummaries) {
      if (summary.date == key) return summary;
    }
    return null;
  }

  /// Closes every day from [from] (or the saved anchor) through yesterday.
  /// A day with no meals gets an explicit empty record. An existing date is
  /// never replaced, so the same day cannot be written twice.
  ///
  /// The AI is not involved. This reads the local diary only.
  Future<int> closePastDays({
    DateTime? now,
    String? from,
    bool save = true,
  }) async {
    final DateTime today = now ?? DateTime.now();
    final String todayKey = dateKeyOf(today);
    String startKey = (from ?? dayCloseAnchor).trim();
    if (DateTime.tryParse(startKey) == null) startKey = todayKey;
    DateTime cursor = DateTime.parse(startKey);
    final DateTime end = DateTime(today.year, today.month, today.day);
    if (!cursor.isBefore(end)) return 0;
    // A corrupt anchor must not write an unbounded number of records.
    final DateTime floor = end.subtract(const Duration(days: 3660));
    if (cursor.isBefore(floor)) cursor = floor;
    final Set<String> existing = <String>{
      for (final DaySummary summary in daySummaries) summary.date,
    };
    final List<DaySummary> added = <DaySummary>[];
    int guard = 0;
    while (cursor.isBefore(end) && guard < 3661) {
      guard++;
      final String key = dateKeyOf(cursor);
      if (!existing.contains(key)) {
        added.add(
          DaySummary.fromEntries(
            key,
            entriesForDateKey(key),
            closedAt: today.millisecondsSinceEpoch,
          ),
        );
      }
      cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
    }
    if (added.isEmpty) return 0;
    daySummaries = <DaySummary>[...added, ...daySummaries]
      ..sort((DaySummary a, DaySummary b) => b.date.compareTo(a.date));
    if (save) _changed(immediate: true);
    return added.length;
  }

  List<FoodEntry> get todayLogs => logsForDate(DateTime.now());

  /// The newest meals across every day, for the Home list. A meal logged
  /// before midnight is still recent a few minutes after it.
  List<FoodEntry> get recentLogs {
    final List<FoodEntry> sorted = logs.toList()
      ..sort((FoodEntry a, FoodEntry b) => b.timestamp.compareTo(a.timestamp));
    return sorted.take(6).toList(growable: false);
  }

  MacroTotals get todayTotals => MacroTotals.of(todayLogs);

  /// True when this device has personal content that must not be replaced by
  /// a second folder without a clear choice.
  bool get hasVaultData =>
      settings.onboardingComplete ||
      logs.isNotEmpty ||
      recipes.isNotEmpty ||
      customFoods.isNotEmpty ||
      workoutLogs.isNotEmpty ||
      weightEntries.isNotEmpty ||
      progressPhotos.isNotEmpty ||
      manualLifts.isNotEmpty ||
      customExercises.isNotEmpty ||
      aiChats.isNotEmpty ||
      daySummaries.isNotEmpty ||
      dayMarks.isNotEmpty ||
      favouriteExercises.isNotEmpty ||
      sessionDraft != null;

  MacroTotals totalsForDateKey(String key) =>
      MacroTotals.of(entriesForDateKey(key));

  WorkoutLog? workoutLogForDateKey(String key) {
    for (final WorkoutLog log in workoutLogs) {
      if (log.date == key) return log;
    }
    return null;
  }

  /// The session one split day has on a date. Two-a-day training is allowed,
  /// so a date alone is not enough to find the right log.
  WorkoutLog? workoutLogForDateKeyAndDay(String key, String dayId) {
    for (final WorkoutLog log in workoutLogs) {
      if (log.date == key && log.dayId == dayId) return log;
    }
    return null;
  }

  bool isWorkoutCompletedToday(String dayId) {
    final String today = dateKeyOf(DateTime.now());
    return workoutLogs.any(
      (WorkoutLog log) => log.date == today && log.dayId == dayId,
    );
  }

  /// Union of weight and photo dates, newest first (used by the Stats screen).
  List<String> get progressDates {
    final Set<String> dates = <String>{
      ...weightEntries.map((WeightEntry e) => e.date),
      ...progressPhotos.map((ProgressPhoto p) => p.date),
    };
    final List<String> sorted = dates.toList()
      ..sort((String a, String b) => b.compareTo(a));
    return sorted;
  }

  WeightEntry? weightForDateKey(String key) {
    for (final WeightEntry entry in weightEntries) {
      if (entry.date == key) return entry;
    }
    return null;
  }

  List<ProgressPhoto> photosForDateKey(String key) => progressPhotos
      .where((ProgressPhoto photo) => photo.date == key)
      .toList(growable: false);

  /// Photos newest first. Photos saved on the same day keep the order they
  /// were stored in, so the latest shot of a day comes first.
  List<ProgressPhoto> get photosNewestFirst {
    final List<ProgressPhoto> list = progressPhotos.toList();
    final Map<String, int> order = <String, int>{
      for (int i = 0; i < list.length; i++) list[i].id: i,
    };
    list.sort((ProgressPhoto a, ProgressPhoto b) {
      final int byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : order[a.id]!.compareTo(order[b.id]!);
    });
    return list;
  }

  /// The newest weigh-in in kilograms, or null before the first one. This is
  /// the one bodyweight the rest of the app should read.
  double? get latestWeightKg {
    final List<WeightEntry> list = weightsOldestFirst;
    if (list.isEmpty) return null;
    final WeightEntry entry = list.last;
    return toKg(entry.weight, entry.unit);
  }

  /// Keeps the profile bodyweight equal to the newest weigh-in. Stats, Ranks,
  /// the profile sheet and the calorie suggestion then read the same number.
  void _syncBodyweightFromWeights() {
    final double? kg = latestWeightKg;
    if (kg == null || !kg.isFinite || kg <= 0) return;
    if ((settings.weightKg - kg).abs() < 0.05) return;
    settings = settings.copyWith(weightKg: kg);
  }

  /// Weigh-ins oldest first, the order the trend line is drawn in.
  List<WeightEntry> get weightsOldestFirst {
    final List<WeightEntry> list = weightEntries.toList()
      ..sort((WeightEntry a, WeightEntry b) => a.date.compareTo(b.date));
    return list;
  }

  /// Every goal phase that applies, oldest first. A profile saved before
  /// phases existed reads as one phase from its first weigh-in.
  List<GoalPhase> get goalPhases =>
      effectiveGoalPhases(settings, weightsOldestFirst);

  ImageProvider imageFor(ProgressPhoto photo) => _photos.image(photo.imageUrl);

  // ---------------------------------------------------------------------------
  // Nutrition log
  // ---------------------------------------------------------------------------

  List<FoodEntry> addLog(FoodDraft draft) => addLogs(<FoodDraft>[draft]);

  /// Adds every draft, preserving order. The web app's loop reused a stale
  /// state closure, so only the last item of a recipe / AI batch was saved;
  /// this is the intended behaviour.
  ///
  /// Returns the entries that were created, with their ids. The assistant
  /// needs the id so it can edit or remove the food it just logged.
  List<FoodEntry> addLogs(Iterable<FoodDraft> drafts) {
    final int stamp = DateTime.now().millisecondsSinceEpoch;
    final List<FoodEntry> created = <FoodEntry>[
      for (final FoodDraft draft in drafts)
        FoodEntry.fromDraft(draft, id: _uuid.v4(), timestamp: stamp),
    ];
    if (created.isEmpty) return const <FoodEntry>[];
    logs = <FoodEntry>[...created, ...logs];
    // A log is user data. Write it before the next screen paints so an
    // immediate export or a force-stop cannot lose it.
    _changed(immediate: true);
    return created;
  }

  void updateLog(FoodEntry entry) {
    logs = logs
        .map((FoodEntry existing) => existing.id == entry.id ? entry : existing)
        .toList(growable: false);
    _changed();
  }

  void deleteLog(String id) {
    logs = logs
        .where((FoodEntry entry) => entry.id != id)
        .toList(growable: false);
    _changed();
  }

  // ---------------------------------------------------------------------------
  // Vault / recipes / settings
  // ---------------------------------------------------------------------------

  void addCustomFood(CustomFood food) {
    customFoods = <CustomFood>[...customFoods, food];
    _changed();
  }

  void updateCustomFood(CustomFood food) {
    customFoods = customFoods
        .map((CustomFood existing) => existing.id == food.id ? food : existing)
        .toList(growable: false);
    _changed();
  }

  void deleteCustomFood(String id) {
    customFoods = customFoods
        .where((CustomFood food) => food.id != id)
        .toList(growable: false);
    _changed();
  }

  void addRecipe(Recipe recipe) {
    recipes = <Recipe>[...recipes, recipe];
    _changed();
  }

  void updateRecipe(Recipe recipe) {
    recipes = recipes
        .map((Recipe existing) => existing.id == recipe.id ? recipe : existing)
        .toList(growable: false);
    _changed();
  }

  void deleteRecipe(String id) {
    recipes = recipes
        .where((Recipe recipe) => recipe.id != id)
        .toList(growable: false);
    _changed();
  }

  void saveSettings(UserSettings value) {
    final String fromUnit = settings.unitSystem;
    if (fromUnit != value.unitSystem) {
      workoutSplit = _convertPlanUnit(workoutSplit, fromUnit, value.unitSystem);
      final SessionDraft? draft = sessionDraft;
      if (draft != null) {
        sessionDraft = draft.copyWith(
          sets: <String, List<SetEntry>>{
            for (final MapEntry<String, List<SetEntry>> entry
                in draft.sets.entries)
              entry.key: <SetEntry>[
                for (final SetEntry set in entry.value)
                  set.copyWith(
                    weight: fromKg(
                      toKg(set.weight, fromUnit),
                      value.unitSystem,
                    ),
                  ),
              ],
          },
        );
      }
    }
    settings = value;
    _changed(immediate: true);
  }

  WorkoutSplit _convertPlanUnit(
    WorkoutSplit split,
    String fromUnit,
    String toUnit,
  ) {
    if (!split.isConfigured) return split;
    final String canonical = canonicalWeightUnit(toUnit);
    return split.copyWith(
      days: <WorkoutDay>[
        for (final WorkoutDay day in split.days)
          day.copyWith(
            exercises: <Exercise>[
              for (final Exercise exercise in day.exercises)
                exercise.copyWith(
                  weight: fromKg(toKg(exercise.weight, fromUnit), toUnit),
                  unit: canonical,
                ),
            ],
          ),
      ],
    );
  }

  /// Starts a new goal phase, or moves the goal inside the current one when it
  /// began today. Picking the goal the user already has does nothing, so
  /// opening the sheet and choosing the same goal never splits a phase. The
  /// old phase keeps its own weigh-ins; nothing before today moves.
  void changeGoal(String goal, {DateTime? at}) {
    if (!GoalPhase.goals.contains(goal)) return;
    final DateTime when = at ?? DateTime.now();
    final String today = dateKeyOf(when);
    final List<GoalPhase> phases = effectiveGoalPhases(
      settings,
      weightsOldestFirst,
      now: when,
    );
    final GoalPhase current = phases.last;
    if (current.goal == goal) return;
    final List<GoalPhase> next = <GoalPhase>[
      for (final GoalPhase phase in phases)
        phase.id == implicitPhaseId
            ? GoalPhase(
                id: _uuid.v4(),
                goal: phase.goal,
                startDate: phase.startDate,
                inferred: phase.inferred,
              )
            : phase,
    ];
    if (current.startDate == today) {
      next[next.length - 1] = next.last.copyWith(goal: goal, inferred: false);
    } else {
      next.add(GoalPhase(id: _uuid.v4(), goal: goal, startDate: today));
    }
    settings = settings.copyWith(goal: goal, goalPhases: next);
    _changed(immediate: true);
  }

  /// The setup screen owns the draft; writing it must not rebuild the shell or
  /// change `isConfigured`, so no listener is notified.
  void saveOnboardingDraft(OnboardingDraft draft) {
    onboardingDraft = draft;
    unawaited(
      _storage.write(
        StorageService.kOnboardingDraft,
        jsonEncode(draft.toJson()),
      ),
    );
  }

  void clearOnboardingDraft() {
    onboardingDraft = const OnboardingDraft();
    unawaited(_storage.write(StorageService.kOnboardingDraft, ''));
  }

  /// The keys currently held on this device. A caller must opt in before any
  /// of these values go into a ZIP `.env`; `buildBackup()` never includes them.
  BackupSecrets get backupSecrets => BackupSecrets(
    gemini: aiConfig.geminiKey.trim(),
    groq: aiConfig.groqKey.trim(),
    usda: foodKeys.usda.trim(),
    spoonacular: foodKeys.spoonacular.trim(),
  );

  /// Applies keys from an imported `.env`. A missing key keeps the current
  /// value; an empty string is not allowed to erase a working key. Returns
  /// false only when the secure store refused a write.
  Future<bool> applyBackupSecrets(BackupSecrets secrets) async {
    bool saved = true;
    if (secrets.gemini.trim().isNotEmpty || secrets.groq.trim().isNotEmpty) {
      saved =
          await saveAiConfig(
            aiConfig.copyWith(
              geminiKey: secrets.gemini.trim().isNotEmpty
                  ? secrets.gemini.trim()
                  : aiConfig.geminiKey,
              groqKey: secrets.groq.trim().isNotEmpty
                  ? secrets.groq.trim()
                  : aiConfig.groqKey,
            ),
          ) &&
          saved;
    }
    if (secrets.usda.trim().isNotEmpty ||
        secrets.spoonacular.trim().isNotEmpty) {
      saved =
          await saveFoodKeys(
            foodKeys.copyWith(
              usda: secrets.usda.trim().isNotEmpty
                  ? secrets.usda.trim()
                  : foodKeys.usda,
              spoonacular: secrets.spoonacular.trim().isNotEmpty
                  ? secrets.spoonacular.trim()
                  : foodKeys.spoonacular,
            ),
          ) &&
          saved;
    }
    return saved;
  }

  /// Keys live in the platform vault, not in preferences. They are absent from
  /// a normal backup; an explicit export can add them as a separate `.env`.
  Future<bool> saveAiConfig(AiConfig value) async {
    aiConfig = value;
    final bool saved = await _storeAiSecrets(value);
    _changed(immediate: true);
    return saved;
  }

  Future<bool> _storeAiSecrets(AiConfig value) async {
    final bool gemini = await _vault.write(VaultKeys.aiGemini, value.geminiKey);
    final bool groq = await _vault.write(VaultKeys.aiGroq, value.groqKey);
    if (!gemini || !groq) {
      storageError.value = 'Could not save the API key in the secure vault. It stays in memory for this session.';
      notifyListeners();
      return false;
    }
    return true;
  }

  /// Food database keys follow the same rule as the AI keys: secure vault,
  /// applied immediately so the next search uses them.
  Future<bool> saveFoodKeys(FoodKeys value) async {
    foodKeys = value;
    AppKeys.applyFoodKeys(usda: value.usda, spoonacular: value.spoonacular);
    FoodService.clearCache();
    final bool saved = await _storeFoodSecrets(value);
    _changed(immediate: true);
    return saved;
  }

  Future<bool> _storeFoodSecrets(FoodKeys value) async {
    final bool usda = await _vault.write(VaultKeys.foodUsda, value.usda);
    final bool spoonacular = await _vault.write(
      VaultKeys.foodSpoonacular,
      value.spoonacular,
    );
    if (!usda || !spoonacular) {
      storageError.value = 'Could not save the food key in the secure vault. It stays in memory for this session.';
      notifyListeners();
      return false;
    }
    return true;
  }

  void setThemeMode(ThemeMode mode) {
    theme.value = mode;
    _changed(immediate: true);
  }

  bool get hasPreRestore => _preRestoreJson.isNotEmpty;

  int? get daysSinceBackup {
    if (lastBackupDate.isEmpty) return null;
    final DateTime? when = DateTime.tryParse(lastBackupDate);
    return DateTime.now()
        .difference(when ?? parseDateKey(lastBackupDate))
        .inDays;
  }

  /// A short human label for the last backup, using the full timestamp when it
  /// exists. Older values stored only a date and still work.
  String? get backupAgeLabel {
    if (lastBackupDate.isEmpty) return null;
    final DateTime? when = DateTime.tryParse(lastBackupDate);
    if (when == null) {
      final int days = daysSinceBackup ?? 0;
      return days <= 0 ? 'today' : '$days days ago';
    }
    final Duration age = DateTime.now().difference(when);
    if (age.inMinutes < 60) return 'less than an hour ago';
    if (age.inHours < 24) return '${age.inHours} hours ago';
    final int days = age.inDays;
    return days <= 1 ? 'yesterday' : '$days days ago';
  }

  bool get backupIsStale => daysSinceBackup == null || daysSinceBackup! >= 14;

  /// Records a successful manual export for the Data page reminder.
  void markBackupExported() {
    lastBackupDate = DateTime.now().toIso8601String();
    unawaited(_storage.write(StorageService.kLastBackup, lastBackupDate));
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // AI chats
  // ---------------------------------------------------------------------------

  AiChat? get latestAiChat => aiChats.isEmpty ? null : aiChats.first;

  AiChat? aiChatById(String? id) {
    if (id == null) return null;
    for (final AiChat chat in aiChats) {
      if (chat.id == id) return chat;
    }
    return null;
  }

  AiChat startAiChat() {
    final int now = DateTime.now().millisecondsSinceEpoch;
    final AiChat chat = AiChat(
      id: _uuid.v4(),
      title: 'New chat',
      createdAt: now,
      updatedAt: now,
      messages: const <AiChatMessage>[],
    );
    aiChats = <AiChat>[chat, ...aiChats];
    _changed();
    return chat;
  }

  void addAiChatMessage(String chatId, AiChatMessage message) {
    bool found = false;
    aiChats = aiChats
        .map((AiChat chat) {
          if (chat.id != chatId) return chat;
          found = true;
          final bool first = chat.messages.isEmpty && message.isUser;
          return chat.copyWith(
            title: first ? _aiTitle(message.text) : chat.title,
            updatedAt: message.timestamp,
            messages: <AiChatMessage>[...chat.messages, message],
          );
        })
        .toList(growable: false);
    if (!found) return;
    aiChats.sort((AiChat a, AiChat b) => b.updatedAt.compareTo(a.updatedAt));
    _changed();
  }

  /// Replaces one saved message, used when a proposed meal becomes logged.
  void updateAiChatMessage(String chatId, AiChatMessage message) {
    bool found = false;
    aiChats = aiChats
        .map((AiChat chat) {
          if (chat.id != chatId) return chat;
          found = true;
          return chat.copyWith(
            updatedAt: DateTime.now().millisecondsSinceEpoch,
            messages: <AiChatMessage>[
              for (final AiChatMessage existing in chat.messages)
                existing.id == message.id ? message : existing,
            ],
          );
        })
        .toList(growable: false);
    if (!found) return;
    aiChats.sort((AiChat a, AiChat b) => b.updatedAt.compareTo(a.updatedAt));
    _changed();
  }

  void deleteAiChat(String id) {
    aiChats = aiChats
        .where((AiChat chat) => chat.id != id)
        .toList(growable: false);
    _changed();
  }

  void clearAiChats() {
    if (aiChats.isEmpty) return;
    aiChats = <AiChat>[];
    _changed();
  }

  static String _aiTitle(String text) {
    final String flat = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (flat.isEmpty) return 'New chat';
    if (flat.length <= 42) return flat;
    return '${flat.substring(0, 42).trimRight()}…';
  }

  // ---------------------------------------------------------------------------
  // Training
  // ---------------------------------------------------------------------------

  static const Set<String> dayMarkValues = <String>{
    'trained',
    'skip',
    'sick',
    'travel',
    'injury',
    'rest',
  };

  String? dayMarkFor(String dateKey) => dayMarks[dateKey];

  bool hasSessionOn(String dateKey) =>
      workoutLogs.any((WorkoutLog log) => log.date == dateKey);

  /// Marks a day on the Today page. Passing the value already stored clears it,
  /// so the sheet's options toggle.
  void setDayMark(String dateKey, String? mark) {
    final Map<String, String> next = Map<String, String>.of(dayMarks);
    if (mark == null || mark == next[dateKey]) {
      if (next.remove(dateKey) == null) return;
    } else {
      if (!dayMarkValues.contains(mark)) return;
      next[dateKey] = mark;
    }
    dayMarks = next;
    _changed();
  }

  void setSplit(WorkoutSplit split) {
    workoutSplit = split;
    _changed();
  }

  void updateExercise(String dayId, Exercise exercise) {
    // Keep one label on disk: `lbs`, never the display-only `lb`.
    final Exercise saved = exercise.copyWith(
      unit: canonicalWeightUnit(exercise.unit),
    );
    setSplit(
      workoutSplit.copyWith(
        days: workoutSplit.days
            .map(
              (WorkoutDay day) => day.id != dayId
                  ? day
                  : day.copyWith(
                      exercises: day.exercises
                          .map((Exercise e) => e.id == saved.id ? saved : e)
                          .toList(growable: false),
                    ),
            )
            .toList(growable: false),
      ),
    );
  }

  void addExercise(String dayId, String name) {
    final Exercise exercise = Exercise(
      id: _uuid.v4(),
      name: name,
      sets: 3,
      reps: '10',
      weight: 0,
      unit: canonicalWeightUnit(settings.unit),
    );
    setSplit(
      workoutSplit.copyWith(
        days: workoutSplit.days
            .map(
              (WorkoutDay day) => day.id != dayId
                  ? day
                  : day.copyWith(
                      exercises: <Exercise>[...day.exercises, exercise],
                    ),
            )
            .toList(growable: false),
      ),
    );
  }

  void deleteExercise(String dayId, String exerciseId) {
    setSplit(
      workoutSplit.copyWith(
        days: workoutSplit.days
            .map(
              (WorkoutDay day) => day.id != dayId
                  ? day
                  : day.copyWith(
                      exercises: day.exercises
                          .where((Exercise e) => e.id != exerciseId)
                          .toList(growable: false),
                    ),
            )
            .toList(growable: false),
      ),
    );
  }

  /// Appends a day and returns its id so the caller can select it.
  String addDay(String title) {
    final WorkoutDay day = WorkoutDay(
      id: _uuid.v4(),
      title: title,
      exercises: const <Exercise>[],
    );
    setSplit(
      workoutSplit.copyWith(days: <WorkoutDay>[...workoutSplit.days, day]),
    );
    return day.id;
  }

  /// Drops [dayId] into [targetId]'s slot, swapping their order. Dropping a day
  /// on itself, or on an unknown id, does nothing.
  void moveDay(String dayId, String targetId) {
    if (dayId == targetId) return;
    final List<WorkoutDay> days = workoutSplit.days.toList();
    final int from = days.indexWhere((WorkoutDay day) => day.id == dayId);
    final int to = days.indexWhere((WorkoutDay day) => day.id == targetId);
    if (from < 0 || to < 0) return;
    final WorkoutDay moved = days.removeAt(from);
    days.insert(to, moved);
    setSplit(workoutSplit.copyWith(days: days));
  }

  void renameDay(String dayId, String title) {
    setSplit(
      workoutSplit.copyWith(
        days: workoutSplit.days
            .map(
              (WorkoutDay day) =>
                  day.id == dayId ? day.copyWith(title: title) : day,
            )
            .toList(growable: false),
      ),
    );
  }

  /// Returns false when the split would end up with no days at all.
  bool deleteDay(String dayId) {
    if (workoutSplit.days.length <= 1) return false;
    setSplit(
      workoutSplit.copyWith(
        days: workoutSplit.days
            .where((WorkoutDay day) => day.id != dayId)
            .toList(growable: false),
      ),
    );
    if (routine.slots.contains(dayId)) {
      setRoutine(
        Routine(<String?>[
          for (final String? slot in routine.slots) slot == dayId ? null : slot,
        ]),
      );
    }
    return true;
  }

  /// Logs today's session. Only exercises with at least one done set enter the
  /// log, and every done set is kept. Returns the new log, or null when there is
  /// nothing to log or the day is already logged today.
  WorkoutLog? completeWorkout(WorkoutDay day, {DateTime? date}) {
    final DateTime now = DateTime.now();
    // A past date is a backdated session. A future date is a mistake and is
    // kept on today so the log never lands ahead of the calendar.
    final String today = dateKeyOf(
      date == null || date.isAfter(now) ? now : date,
    );
    if (workoutLogForDateKeyAndDay(today, day.id) != null) return null;
    final SessionDraft draft = draftFor(day);
    final List<Exercise> logged = <Exercise>[];
    for (final Exercise exercise in day.exercises) {
      final Exercise? row = _loggedExercise(day, exercise, draft);
      if (row != null) logged.add(row);
    }
    if (logged.isEmpty) return null;
    final WorkoutLog log = WorkoutLog(
      id: _uuid.v4(),
      date: today,
      dayId: day.id,
      dayTitle: day.title,
      exercises: logged,
    );
    workoutLogs = <WorkoutLog>[log, ...workoutLogs];
    _clearOffMark(today);
    // The draft stays so the ticks and entered sets are still on screen after
    // logging; it is replaced when another day or another date opens.
    _changed(immediate: true);
    return log;
  }

  /// A logged session replaces a "skip" or "rest" mark on the same day.
  void _clearOffMark(String dateKey) {
    final String? mark = dayMarks[dateKey];
    if (mark != 'skip' && mark != 'rest') return;
    dayMarks = Map<String, String>.of(dayMarks)..remove(dateKey);
  }

  /// Logs the day's plan on another calendar day, replacing any session that
  /// day already has.
  WorkoutLog logWorkoutOn(WorkoutDay day, String dateKey) {
    final WorkoutLog log = WorkoutLog(
      id: _uuid.v4(),
      date: dateKey,
      dayId: day.id,
      dayTitle: day.title,
      exercises: day.exercises.toList(growable: false),
    );
    workoutLogs = <WorkoutLog>[
      log,
      ...workoutLogs.where((WorkoutLog existing) => existing.date != dateKey),
    ];
    _clearOffMark(dateKey);
    _changed(immediate: true);
    return log;
  }

  /// One logged exercise, or null when no set was ticked. The whole set list
  /// is kept; the flat weight/reps fields stay as a summary for old readers.
  Exercise? _loggedExercise(
    WorkoutDay day,
    Exercise exercise,
    SessionDraft draft,
  ) {
    final List<SetEntry> done = setsFor(
      day,
      exercise,
    ).where((SetEntry entry) => entry.done).toList(growable: false);
    if (done.isEmpty) return null;
    final SetEntry last = done.last;
    return exercise.copyWith(
      sets: done.length,
      weight: last.weight,
      reps: last.reps.toString(),
      performedSets: <PerformedSet>[
        for (final SetEntry entry in done)
          PerformedSet(weight: entry.weight, reps: entry.reps),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Week routine, exercise library and the session in progress
  // ---------------------------------------------------------------------------

  void setRoutine(Routine value) {
    routine = value;
    settings = settings.copyWith(routineConfigured: true);
    _changed();
  }

  void assignWeekday(int weekdayIndex, String? value) {
    setRoutine(routine.assign(weekdayIndex, value));
  }

  void toggleFavourite(String catalogId) {
    if (catalogId.isEmpty) return;
    final Set<String> next = Set<String>.of(favouriteExercises);
    if (!next.remove(catalogId)) next.add(catalogId);
    favouriteExercises = next;
    _changed();
  }

  void addCustomExercise(CatalogExercise exercise) {
    customExercises = <CatalogExercise>[
      ...customExercises,
      exercise.copyWith(custom: true),
    ];
    _changed();
  }

  void deleteCustomExercise(String id) {
    customExercises = customExercises
        .where((CatalogExercise e) => e.id != id)
        .toList(growable: false);
    _changed();
  }

  /// Adds a library or custom exercise to [dayId] and returns the new row id.
  String addLibraryExercise(
    String dayId,
    CatalogExercise source, {
    int sets = 3,
  }) {
    final Exercise exercise = Exercise(
      id: _uuid.v4(),
      name: source.name,
      sets: sets,
      reps: source.mode == 'time'
          ? '60'
          : (source.mode == 'distance' ? '1' : '10'),
      weight: 0,
      unit: canonicalWeightUnit(settings.unit),
      catalogId: source.custom ? '' : source.id,
      mode: source.mode,
      muscles: source.muscles,
      equipment: source.equipment,
      art: source.art,
      steps: source.steps,
      demo: source.demo,
    );
    setSplit(
      workoutSplit.copyWith(
        days: workoutSplit.days
            .map(
              (WorkoutDay day) => day.id != dayId
                  ? day
                  : day.copyWith(
                      exercises: <Exercise>[...day.exercises, exercise],
                    ),
            )
            .toList(growable: false),
      ),
    );
    return exercise.id;
  }

  /// Swaps the movement behind an exercise row and keeps the row id, so the
  /// session draft that belongs to it stays attached.
  void replaceExercise(
    String dayId,
    String exerciseId,
    CatalogExercise source,
  ) {
    final Exercise? current = _exerciseById(exerciseId);
    if (current == null) return;
    updateExercise(
      dayId,
      current.copyWith(
        name: source.name,
        reps: source.mode == 'time'
            ? '60'
            : (source.mode == 'distance' ? '1' : '10'),
        weight: 0,
        catalogId: source.custom ? '' : source.id,
        mode: source.mode,
        muscles: source.muscles,
        equipment: source.equipment,
        art: source.art,
        steps: source.steps,
        demo: source.demo,
      ),
    );
  }

  Exercise? _exerciseById(String exerciseId) {
    for (final WorkoutDay day in workoutSplit.days) {
      for (final Exercise exercise in day.exercises) {
        if (exercise.id == exerciseId) return exercise;
      }
    }
    return null;
  }

  /// Moves one exercise to a new index inside its day, used by the drag on the
  /// exercise list.
  void moveExerciseTo(String dayId, String exerciseId, int to) {
    final int dayIndex = workoutSplit.days.indexWhere(
      (WorkoutDay day) => day.id == dayId,
    );
    if (dayIndex < 0) return;
    final List<Exercise> exercises = workoutSplit.days[dayIndex].exercises
        .toList();
    final int from = exercises.indexWhere((Exercise e) => e.id == exerciseId);
    if (from < 0) return;
    final int target = to.clamp(0, exercises.length - 1);
    if (target == from) return;
    exercises.insert(target, exercises.removeAt(from));
    final List<WorkoutDay> days = workoutSplit.days.toList();
    days[dayIndex] = days[dayIndex].copyWith(exercises: exercises);
    setSplit(workoutSplit.copyWith(days: days));
  }

  /// Removes the session logged on [dateKey] and keeps the draft, so the user
  /// can add the exercises they forgot and log the day again. Removes every
  /// session on that date; the UI uses [deleteWorkoutLog] so a second session
  /// on the same day survives.
  void undoWorkoutOn(String dateKey) {
    final List<WorkoutLog> next = workoutLogs
        .where((WorkoutLog log) => log.date != dateKey)
        .toList(growable: false);
    if (next.length == workoutLogs.length) return;
    workoutLogs = next;
    _changed();
  }

  /// Removes exactly one logged session and leaves every other session intact.
  void deleteWorkoutLog(String id) {
    final List<WorkoutLog> next = workoutLogs
        .where((WorkoutLog log) => log.id != id)
        .toList(growable: false);
    if (next.length == workoutLogs.length) return;
    workoutLogs = next;
    _changed();
  }

  /// Moves one exercise inside its day by [delta] places, clamped to the list.
  void moveExercise(String dayId, String exerciseId, int delta) {
    final List<WorkoutDay> days = workoutSplit.days.toList();
    final int dayIndex = days.indexWhere((WorkoutDay day) => day.id == dayId);
    if (dayIndex < 0) return;
    final List<Exercise> exercises = days[dayIndex].exercises.toList();
    final int from = exercises.indexWhere((Exercise e) => e.id == exerciseId);
    final int to = from + delta;
    if (from < 0 || to < 0 || to >= exercises.length) return;
    exercises.insert(to, exercises.removeAt(from));
    days[dayIndex] = days[dayIndex].copyWith(exercises: exercises);
    setSplit(workoutSplit.copyWith(days: days));
  }

  /// Stores the tip for one exercise. A pinned note stays on every visit; an
  /// unpinned one shows once and is removed when that visit ends.
  void setExerciseNote(
    String dayId,
    String exerciseId,
    String note, {
    bool pinned = true,
  }) {
    final Exercise? current = _exerciseById(exerciseId);
    if (current == null) return;
    updateExercise(dayId, current.copyWith(note: note, notePinned: pinned));
  }

  void setDayMuscles(String dayId, List<String> muscles) {
    _patchDay(dayId, (WorkoutDay day) => day.copyWith(muscles: muscles));
  }

  void setDayIcon(String dayId, String icon) {
    _patchDay(dayId, (WorkoutDay day) => day.copyWith(icon: icon));
  }

  /// Stores the day's comment. A pinned note stays until it is edited; an
  /// unpinned one is removed when the user closes it.
  void setDayNote(String dayId, String note, {bool pinned = true}) {
    _patchDay(
      dayId,
      (WorkoutDay day) => day.copyWith(note: note, notePinned: pinned),
    );
  }

  void clearDayNote(String dayId) => setDayNote(dayId, '');

  void _patchDay(String dayId, WorkoutDay Function(WorkoutDay day) change) {
    setSplit(
      workoutSplit.copyWith(
        days: workoutSplit.days
            .map((WorkoutDay day) => day.id == dayId ? change(day) : day)
            .toList(growable: false),
      ),
    );
  }

  /// Swaps which days two weekdays run, used by the drag on the Train week row.
  void swapWeekdays(int a, int b) {
    if (a == b) return;
    setRoutine(routine.swapped(a, b));
  }

  /// The draft for [day], restarted when the stored one belongs to another day
  /// or date. Pure: opening the page does not write anything.
  SessionDraft draftFor(WorkoutDay day) {
    final String today = dateKeyOf(DateTime.now());
    final SessionDraft? current = sessionDraft;
    if (current != null &&
        current.dayId == day.id &&
        current.dateKey == today) {
      return current;
    }
    return SessionDraft.startFor(day, today);
  }

  /// Rows for one exercise, filled from the plan when the draft has none yet.
  List<SetEntry> setsFor(WorkoutDay day, Exercise exercise) {
    final List<SetEntry> rows = draftFor(day).setsFor(exercise.id);
    return rows.isNotEmpty ? rows : SessionDraft.planSets(exercise);
  }

  bool isDraftChecked(WorkoutDay day, Exercise exercise) =>
      draftFor(day).isChecked(exercise.id);

  void _saveDraft(SessionDraft draft) {
    sessionDraft = draft;
    _changed();
  }

  /// Remembers that the mark-all warning was shown today, so the next
  /// checkpoint of the same day marks straight away.
  void acknowledgeMarkAll(WorkoutDay day) {
    final SessionDraft draft = draftFor(day);
    if (draft.markAllTold) return;
    _saveDraft(draft.copyWith(markAllTold: true));
  }

  void toggleDraftCheck(WorkoutDay day, Exercise exercise) {
    final SessionDraft draft = draftFor(day);
    final Set<String> done = Set<String>.of(draft.done);
    if (!done.remove(exercise.id)) done.add(exercise.id);
    _saveDraft(draft.copyWith(done: done));
  }

  void updateDraftSet(
    WorkoutDay day,
    Exercise exercise,
    int index, {
    double? weight,
    int? reps,
    bool? done,
  }) {
    final SessionDraft draft = draftFor(day);
    final List<SetEntry> rows = setsFor(day, exercise).toList();
    if (index < 0 || index >= rows.length) return;
    rows[index] = rows[index].copyWith(weight: weight, reps: reps, done: done);
    final Set<String> checked = Set<String>.of(draft.done);
    // Finishing every set checks the exercise by itself, as GymMane does; a
    // set taken back unchecks it again. Weight edits leave the check alone.
    if (done != null) {
      if (rows.every((SetEntry entry) => entry.done)) {
        checked.add(exercise.id);
      } else {
        checked.remove(exercise.id);
      }
    }
    _saveDraft(
      draft.copyWith(
        sets: <String, List<SetEntry>>{...draft.sets, exercise.id: rows},
        done: checked,
      ),
    );
  }

  /// Adds one row, or returns false at the 30-set cap so the screen can say
  /// why the button did nothing.
  bool addDraftSet(WorkoutDay day, Exercise exercise) {
    final SessionDraft draft = draftFor(day);
    final List<SetEntry> rows = setsFor(day, exercise).toList();
    if (rows.length >= 30) return false;
    rows.add(rows.isEmpty ? const SetEntry() : rows.last);
    _saveDraft(
      draft.copyWith(
        sets: <String, List<SetEntry>>{...draft.sets, exercise.id: rows},
      ),
    );
    return true;
  }

  void removeDraftSet(WorkoutDay day, Exercise exercise, int index) {
    final SessionDraft draft = draftFor(day);
    final List<SetEntry> rows = setsFor(day, exercise).toList();
    if (rows.length <= 1 || index < 0 || index >= rows.length) return;
    rows.removeAt(index);
    _saveDraft(
      draft.copyWith(
        sets: <String, List<SetEntry>>{...draft.sets, exercise.id: rows},
      ),
    );
  }

  void resetDraft() {
    if (sessionDraft == null) return;
    sessionDraft = null;
    _changed();
  }

  // ---------------------------------------------------------------------------
  // Weight + progress photos
  // ---------------------------------------------------------------------------

  void addWeight(double weight, String unit) {
    if (!weight.isFinite || weight <= 0) return;
    final String today = dateKeyOf(DateTime.now());
    final List<WeightEntry> others = weightEntries
        .where((WeightEntry entry) => entry.date != today)
        .toList();
    // Store canonical kilograms; the entry keeps a unit label for old backups.
    final WeightEntry entry = WeightEntry(
      id: _uuid.v4(),
      date: today,
      weight: toKg(weight, unit),
      unit: 'kg',
    );
    weightEntries = <WeightEntry>[entry, ...others]
      ..sort((WeightEntry a, WeightEntry b) => b.date.compareTo(a.date));
    _syncBodyweightFromWeights();
    _changed(immediate: true);
  }

  void addWeightForDate(String dateKey, double weight, String unit) {
    if (!weight.isFinite || weight <= 0) return;
    if (weightForDateKey(dateKey) != null) return;
    final WeightEntry entry = WeightEntry(
      id: _uuid.v4(),
      date: dateKey,
      weight: toKg(weight, unit),
      unit: 'kg',
    );
    weightEntries = <WeightEntry>[...weightEntries, entry]
      ..sort((WeightEntry a, WeightEntry b) => b.date.compareTo(a.date));
    _syncBodyweightFromWeights();
    _changed(immediate: true);
  }

  void updateWeight(String id, double weight, {String unit = 'kg'}) {
    if (!weight.isFinite || weight <= 0) return;
    final double kg = toKg(weight, unit);
    weightEntries = weightEntries
        .map(
          (WeightEntry entry) =>
              entry.id == id ? entry.copyWith(weight: kg, unit: 'kg') : entry,
        )
        .toList(growable: false);
    _syncBodyweightFromWeights();
    _changed(immediate: true);
  }

  void deleteWeight(String id) {
    weightEntries = weightEntries
        .where((WeightEntry entry) => entry.id != id)
        .toList(growable: false);
    _syncBodyweightFromWeights();
    _changed(immediate: true);
  }

  // ---------------------------------------------------------------------------
  // Strength PRs logged by hand
  // ---------------------------------------------------------------------------

  void addManualLift(ManualLift lift) {
    manualLifts = <ManualLift>[lift, ...manualLifts];
    // A rank must survive leaving the page or closing the app right after
    // the PR is saved.
    _changed(immediate: true);
  }

  void deleteManualLift(String id) {
    manualLifts = manualLifts
        .where((ManualLift lift) => lift.id != id)
        .toList(growable: false);
    // An undo is user data too. Save it before the next paint, so a force-stop
    // right after the tap cannot bring the PR back.
    _changed(immediate: true);
  }

  Future<void> addPhoto(Uint8List bytes) async {
    final String ref = await _photos.store(bytes, 'jpg');
    if (_disposed) return;
    progressPhotos = <ProgressPhoto>[
      ProgressPhoto(
        id: _uuid.v4(),
        date: dateKeyOf(DateTime.now()),
        imageUrl: ref,
      ),
      ...progressPhotos,
    ];
    _changed();
  }

  /// Stores the user's words on one photo. Empty text clears the note.
  void setPhotoNote(String id, String note) {
    final String trimmed = note.trim();
    bool changed = false;
    final List<ProgressPhoto> next = <ProgressPhoto>[];
    for (final ProgressPhoto photo in progressPhotos) {
      if (photo.id == id && photo.note != trimmed) {
        next.add(photo.copyWith(note: trimmed));
        changed = true;
      } else {
        next.add(photo);
      }
    }
    if (!changed) return;
    progressPhotos = next;
    _changed();
  }

  Future<void> deletePhoto(String id) async {
    ProgressPhoto? removed;
    for (final ProgressPhoto photo in progressPhotos) {
      if (photo.id == id) removed = photo;
    }
    progressPhotos = progressPhotos
        .where((ProgressPhoto photo) => photo.id != id)
        .toList(growable: false);
    _changed();
    if (removed != null) await _photos.delete(removed.imageUrl);
  }

  // ---------------------------------------------------------------------------
  // Backup
  // ---------------------------------------------------------------------------

  Future<AppBackup> buildBackup() async {
    final List<ProgressPhoto> portable = <ProgressPhoto>[];
    for (final ProgressPhoto photo in progressPhotos) {
      portable.add(
        ProgressPhoto(
          id: photo.id,
          date: photo.date,
          imageUrl: await _photos.toDataUrl(photo.imageUrl),
          note: photo.note,
        ),
      );
    }
    return AppBackup(
      version: AppBackup.currentVersion,
      timestamp: DateTime.now().toIso8601String(),
      settings: settings,
      logs: logs,
      customFoods: customFoods,
      workoutSplit: await _portableSplit(workoutSplit),
      workoutLogs: await _portableLogs(workoutLogs),
      weightEntries: weightEntries,
      progressPhotos: portable,
      recipes: recipes,
      daySummaries: daySummaries,
      dayCloseAnchor: dayCloseAnchor,
      dayMarks: dayMarks,
      routine: routine,
      manualLifts: manualLifts,
      customExercises: await _portableCatalog(customExercises),
      favouriteExercises: favouriteExercises.toList(growable: false),
      sessionDraft: sessionDraft,
      aiChats: aiChats,
      aiSettings: AiBackupSettings(
        geminiModel: aiConfig.geminiModel,
        groqModel: aiConfig.groqModel,
        webSearch: aiConfig.webSearch,
        preferredProvider: aiConfig.preferredProvider,
      ),
      theme: _themeName(theme.value),
      appVersion: AppBackup.currentAppVersion,
      buildNumber: AppBackup.currentBuild,
      platform: kIsWeb ? 'web' : defaultTargetPlatform.name,
    );
  }

  /// Adds the portable records in [backup] to this device without replacing
  /// the current profile, split, routine, theme or AI preferences.
  ///
  /// Returns the number of new records, 0 when the file is already present, or
  /// null when the merged vault could not be saved.
  Future<int?> mergeBackup(
    AppBackup backup, {
    bool keepSnapshot = true,
    bool allowWithoutSnapshot = false,
  }) async {
    final AppBackup current = await buildBackup();
    final BackupMergeResult merged = mergeBackups(
      current: current,
      incoming: backup,
      newId: _uuid.v4,
    );
    if (!merged.hasNewData) return 0;
    final bool saved = await restore(
      merged.backup,
      keepSnapshot: keepSnapshot,
      allowWithoutSnapshot: allowWithoutSnapshot,
    );
    return saved ? merged.added : null;
  }

  Future<bool> restore(
    AppBackup backup, {
    bool keepSnapshot = true,
    bool allowWithoutSnapshot = false,
  }) async {
    restoreSnapshotFailed = false;
    AppBackup? before;
    if (keepSnapshot) {
      final AppBackup current = await buildBackup();
      before = current;
      final String snapshot = jsonEncode(current.toJson());
      if (!await _storage.write(StorageService.kPreRestore, snapshot)) {
        if (!allowWithoutSnapshot) {
          restoreSnapshotFailed = true;
          storageError.value =
              'Could not save a restore snapshot. Free up storage first.';
          notifyListeners();
          return false;
        }
        // This restore cannot be undone. An older snapshot must not pretend
        // that it belongs to this action.
        _preRestoreJson = '';
        await _storage.write(StorageService.kPreRestore, '');
        await _storage.write(StorageService.kPreRestoreMarker, 'none');
        storageError.value = null;
      } else {
        _preRestoreJson = snapshot;
        await _storage.write(StorageService.kPreRestoreMarker, 'snapshot');
      }
    }
    final List<ProgressPhoto> previousPhotos = progressPhotos;
    final Set<String> previousMedia = _mediaRefs(
      previousPhotos,
      customExercises,
      workoutSplit,
      workoutLogs,
    );
    final AppBackup previous = before ?? await buildBackup();
    final List<ProgressPhoto> restored = await _applyBackup(backup);
    final bool saved = await persistNow();
    if (!saved) {
      // Put the old vault back in memory. A partial write must not leave the
      // screen showing a vault that will not be there after a restart.
      try {
        await _applyBackup(previous);
      } catch (_) {
        // The old media can still be missing. The saved preferences were
        // rolled back by StorageService.writeAll.
      }
      notifyListeners();
      return false;
    }
    if (saved) {
      // The current vault came from this file, so the reminder should show the
      // file's age, not the date of an export made before the restore.
      final DateTime? made = DateTime.tryParse(backup.timestamp);
      lastBackupDate = made?.toIso8601String() ?? '';
      await _storage.write(StorageService.kLastBackup, lastBackupDate);
      // The restore writes new media files; the old ones are now orphans.
      final Set<String> kept = _mediaRefs(
        restored,
        customExercises,
        workoutSplit,
        workoutLogs,
      );
      for (final String ref in previousMedia) {
        if (!kept.contains(ref)) await _photos.delete(ref);
      }
    }
    notifyListeners();
    return saved;
  }

  /// Applies a backup to memory and materialises its media. The caller writes
  /// preferences and can apply the previous backup again when that write fails.
  Future<List<ProgressPhoto>> _applyBackup(AppBackup backup) async {
    settings = backup.settings;
    logs = backup.logs;
    _repairLogTimestamps();
    customFoods = backup.customFoods;
    workoutSplit = await _localSplit(backup.workoutSplit);
    workoutLogs = await _localLogs(backup.workoutLogs);
    dayMarks = Map<String, String>.of(backup.dayMarks);
    weightEntries = backup.weightEntries;
    recipes = backup.recipes;
    daySummaries = backup.daySummaries;
    dayCloseAnchor = backup.dayCloseAnchor;
    routine = backup.routine;
    manualLifts = backup.manualLifts;
    customExercises = await _localCatalog(backup.customExercises);
    favouriteExercises = backup.favouriteExercises.toSet();
    sessionDraft = backup.sessionDraft;
    aiChats = backup.aiChats;
    // Theme and AI preferences first shipped in 1.1. A 1.0 file, or a 1.1
    // file with a missing block, must not reset the device choices.
    if (backup.version != '1.0') {
      if (backup.hasAiSettings) {
        aiConfig = aiConfig.copyWith(
          geminiModel: AiConfig.normalizeGeminiModel(
            backup.aiSettings.geminiModel,
          ),
          groqModel: backup.aiSettings.groqModel,
          webSearch: backup.aiSettings.webSearch,
          preferredProvider: backup.aiSettings.preferredProvider,
        );
      }
      if (backup.hasTheme) {
        theme.value = switch (backup.theme) {
          'dark' => ThemeMode.dark,
          'system' => ThemeMode.system,
          _ => ThemeMode.light,
        };
      }
    }
    onboardingDraft = const OnboardingDraft();
    final List<ProgressPhoto> restored = <ProgressPhoto>[];
    for (final ProgressPhoto photo in backup.progressPhotos) {
      restored.add(
        ProgressPhoto(
          id: photo.id,
          date: photo.date,
          imageUrl: await _photos.fromDataUrl(photo.imageUrl),
          note: photo.note,
        ),
      );
    }
    progressPhotos = restored;
    _syncBodyweightFromWeights();
    return restored;
  }

  String _themeName(ThemeMode mode) => mode == ThemeMode.dark
      ? 'dark'
      : mode == ThemeMode.system
      ? 'system'
      : 'light';

  Future<String> _portableDemo(String demo) async {
    if (demo.isEmpty || demo.startsWith('http') || demo.startsWith('data:')) {
      return demo;
    }
    return _photos.toDataUrl(demo);
  }

  Future<String> _localDemo(String demo) async {
    if (demo.isEmpty || demo.startsWith('http')) return demo;
    return _photos.fromDataUrl(demo);
  }

  Future<List<Exercise>> _portableExercises(List<Exercise> exercises) async {
    final List<Exercise> next = <Exercise>[];
    for (final Exercise exercise in exercises) {
      next.add(exercise.copyWith(demo: await _portableDemo(exercise.demo)));
    }
    return next;
  }

  Future<List<Exercise>> _localExercises(List<Exercise> exercises) async {
    final List<Exercise> next = <Exercise>[];
    for (final Exercise exercise in exercises) {
      next.add(exercise.copyWith(demo: await _localDemo(exercise.demo)));
    }
    return next;
  }

  Future<WorkoutSplit> _portableSplit(WorkoutSplit split) async {
    final List<WorkoutDay> days = <WorkoutDay>[];
    for (final WorkoutDay day in split.days) {
      days.add(
        day.copyWith(exercises: await _portableExercises(day.exercises)),
      );
    }
    return split.copyWith(days: days);
  }

  Future<WorkoutSplit> _localSplit(WorkoutSplit split) async {
    final List<WorkoutDay> days = <WorkoutDay>[];
    for (final WorkoutDay day in split.days) {
      days.add(day.copyWith(exercises: await _localExercises(day.exercises)));
    }
    return split.copyWith(days: days);
  }

  Future<List<WorkoutLog>> _portableLogs(List<WorkoutLog> logs) async {
    final List<WorkoutLog> next = <WorkoutLog>[];
    for (final WorkoutLog log in logs) {
      next.add(
        WorkoutLog(
          id: log.id,
          date: log.date,
          dayId: log.dayId,
          dayTitle: log.dayTitle,
          exercises: await _portableExercises(log.exercises),
        ),
      );
    }
    return next;
  }

  Future<List<WorkoutLog>> _localLogs(List<WorkoutLog> logs) async {
    final List<WorkoutLog> next = <WorkoutLog>[];
    for (final WorkoutLog log in logs) {
      next.add(
        WorkoutLog(
          id: log.id,
          date: log.date,
          dayId: log.dayId,
          dayTitle: log.dayTitle,
          exercises: await _localExercises(log.exercises),
        ),
      );
    }
    return next;
  }

  Future<List<CatalogExercise>> _portableCatalog(
    List<CatalogExercise> exercises,
  ) async {
    final List<CatalogExercise> next = <CatalogExercise>[];
    for (final CatalogExercise exercise in exercises) {
      next.add(exercise.copyWith(demo: await _portableDemo(exercise.demo)));
    }
    return next;
  }

  Future<List<CatalogExercise>> _localCatalog(
    List<CatalogExercise> exercises,
  ) async {
    final List<CatalogExercise> next = <CatalogExercise>[];
    for (final CatalogExercise exercise in exercises) {
      next.add(exercise.copyWith(demo: await _localDemo(exercise.demo)));
    }
    return next;
  }

  Set<String> _mediaRefs(
    List<ProgressPhoto> photos,
    List<CatalogExercise> catalog,
    WorkoutSplit split,
    List<WorkoutLog> logs,
  ) {
    final Set<String> refs = <String>{
      for (final ProgressPhoto photo in photos)
        if (photo.imageUrl.isNotEmpty) photo.imageUrl,
    };
    for (final CatalogExercise exercise in catalog) {
      if (exercise.demo.isNotEmpty) refs.add(exercise.demo);
    }
    for (final WorkoutDay day in split.days) {
      for (final Exercise exercise in day.exercises) {
        if (exercise.demo.isNotEmpty) refs.add(exercise.demo);
      }
    }
    for (final WorkoutLog log in logs) {
      for (final Exercise exercise in log.exercises) {
        if (exercise.demo.isNotEmpty) refs.add(exercise.demo);
      }
    }
    return refs;
  }

  /// Puts back the vault from before the last restore.
  Future<bool> undoRestore() async {
    final String raw = _preRestoreJson;
    if (raw.isEmpty) return false;
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return false;
    final bool saved = await restore(
      AppBackup.fromJson(decoded),
      keepSnapshot: false,
    );
    if (saved) {
      _preRestoreJson = '';
      await _storage.write(StorageService.kPreRestore, '');
      await _storage.write(StorageService.kPreRestoreMarker, 'none');
    }
    return saved;
  }

  // ---------------------------------------------------------------------------
  // Persistence
  // ---------------------------------------------------------------------------

  void _changed({bool immediate = false}) {
    if (_disposed) return;
    notifyListeners();
    if (immediate) {
      unawaited(persistNow());
      return;
    }
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(milliseconds: 200), () {
      unawaited(persistNow());
    });
  }

  /// The queued write, including writes started by `immediate` saves.
  Future<bool> get pendingSave => _persistChain;

  /// Serialises full vault writes. A later save waits for the earlier one, so
  /// an older snapshot can never finish last and overwrite a newer entry.
  Future<bool> persistNow() {
    if (_disposed) return Future<bool>.value(true);
    // A burst of entries shares one queued write. The write builds its map when
    // it runs, so the shared write already contains every entry added before it
    // starts. A call made while the write is running queues the next one.
    final Completer<bool>? pending = _persistWait;
    if (pending != null) return pending.future;
    final Completer<bool> done = Completer<bool>();
    _persistWait = done;
    _persistChain = _persistChain
        .then((_) async {
          _persistWait = null;
          final bool saved = await _writeVault();
          if (!done.isCompleted) done.complete(saved);
          return saved;
        })
        .catchError((Object error, StackTrace stack) {
          // Only clear the slot if another call has not already queued the next
          // write while this one was running.
          if (identical(_persistWait, done)) _persistWait = null;
          if (!done.isCompleted) done.complete(false);
          return false;
        });
    return done.future;
  }

  Future<bool> _writeVault() async {
    if (_disposed) return true;
    final Stopwatch watch = Stopwatch()..start();
    final bool saved = await _storage.writeAll(<String, String>{
      StorageService.kSettings: jsonEncode(settings.toJson()),
      StorageService.kLogs: jsonEncode(
        logs.map((FoodEntry e) => e.toJson()).toList(),
      ),
      StorageService.kRecipes: jsonEncode(
        recipes.map((Recipe r) => r.toJson()).toList(),
      ),
      StorageService.kCustomFoods: jsonEncode(
        customFoods.map((CustomFood f) => f.toJson()).toList(),
      ),
      StorageService.kDaySummaries: jsonEncode(
        daySummaries.map((DaySummary s) => s.toJson()).toList(),
      ),
      StorageService.kDayCloseStart: dayCloseAnchor,
      StorageService.kWorkoutSplit: jsonEncode(workoutSplit.toJson()),
      StorageService.kWorkoutLogs: jsonEncode(
        workoutLogs.map((WorkoutLog l) => l.toJson()).toList(),
      ),
      StorageService.kDayMarks: jsonEncode(dayMarks),
      StorageService.kRoutine: jsonEncode(routine.toJson()),
      StorageService.kFavourites: jsonEncode(
        favouriteExercises.toList(growable: false),
      ),
      StorageService.kCustomExercises: jsonEncode(
        customExercises.map((CatalogExercise e) => e.toJson()).toList(),
      ),
      StorageService.kSessionDraft: sessionDraft == null
          ? ''
          : jsonEncode(sessionDraft!.toJson()),
      StorageService.kWeightEntries: jsonEncode(
        weightEntries.map((WeightEntry e) => e.toJson()).toList(),
      ),
      StorageService.kProgressPhotos: jsonEncode(
        progressPhotos.map((ProgressPhoto p) => p.toJson()).toList(),
      ),
      StorageService.kManualLifts: jsonEncode(
        manualLifts.map((ManualLift l) => l.toJson()).toList(),
      ),
      StorageService.kTheme: theme.value == ThemeMode.dark
          ? 'dark'
          : theme.value == ThemeMode.system
          ? 'system'
          : 'light',
      StorageService.kAi: jsonEncode(
        aiConfig.copyWith(geminiKey: '', groqKey: '').toJson(),
      ),
      StorageService.kAiChats: jsonEncode(
        aiChats.map((AiChat chat) => chat.toJson()).toList(),
      ),
      StorageService.kFoodKeys: jsonEncode(const FoodKeys().toJson()),
      StorageService.kOnboardingDraft: onboardingDraft.hasContent
          ? jsonEncode(onboardingDraft.toJson())
          : '',
    });
    watch.stop();
    lastSaveMicros = watch.elapsedMicroseconds;
    if (_disposed) return saved;
    if (!saved) {
      storageError.value =
          'Storage is full or unavailable. Recent changes may not be saved.';
      if (!_disposed) notifyListeners();
    } else if (storageError.value != null) {
      storageError.value = null;
    }
    return saved;
  }

  /// Called by the shell after it has shown the storage message.
  void clearStorageError() => storageError.value = null;

  /// An entry written before timestamps existed sorted to 1970 and vanished
  /// from the Home list. Give it a recent stamp while keeping its list order.
  void _repairLogTimestamps() {
    final int now = DateTime.now().millisecondsSinceEpoch;
    bool changed = false;
    final List<FoodEntry> next = <FoodEntry>[];
    for (int i = 0; i < logs.length; i++) {
      final FoodEntry entry = logs[i];
      if (entry.timestamp > 0) {
        next.add(entry);
      } else {
        next.add(entry.copyWith(timestamp: now - i * 60000));
        changed = true;
      }
    }
    if (!changed) return;
    logs = next;
    unawaited(
      _storage.write(
        StorageService.kLogs,
        jsonEncode(logs.map((FoodEntry entry) => entry.toJson()).toList()),
      ),
    );
  }

  T? _readObject<T>(String key, T Function(Map<String, dynamic>) parse) {
    final String? raw = _storage.read(key);
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final Map<String, dynamic> map = jMap(jsonDecode(raw));
      if (map.isEmpty) return null;
      return parse(map);
    } catch (_) {
      return null;
    }
  }

  List<String> _readStringList(String key) {
    final String? raw = _storage.read(key);
    if (raw == null || raw.trim().isEmpty) return const <String>[];
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return const <String>[];
      return decoded.whereType<String>().toList(growable: false);
    } catch (_) {
      return const <String>[];
    }
  }

  Map<String, String> _readStringMap(String key) {
    final String? raw = _storage.read(key);
    if (raw == null || raw.trim().isEmpty) return <String, String>{};
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, String>{};
      return <String, String>{
        for (final MapEntry<Object?, Object?> entry in decoded.entries)
          entry.key.toString(): entry.value.toString(),
      };
    } catch (_) {
      return <String, String>{};
    }
  }

  List<T>? _readList<T>(String key, T Function(Map<String, dynamic>) parse) {
    final String? raw = _storage.read(key);
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded.map((Object? item) => parse(jMap(item))).toList();
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _persistTimer?.cancel();
    theme.dispose();
    storageError.dispose();
    super.dispose();
  }
}
