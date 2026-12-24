// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:shared_preferences/shared_preferences.dart';

import 'local_mirror.dart';

/// Two-layer local vault.
///
/// `SharedPreferences` is the fast cache. On mobile and desktop a JSON file per
/// key under the app-support folder is the durable copy. The cache is read
/// first; when a value is missing or is not valid JSON, the folder copy is
/// used. Web keeps the preference layer only, because a browser has no app
/// folder.
///
/// Key names stay the exact names the web app used in `localStorage`.
class StorageService {
  StorageService(
    this._prefs, {
    LocalMirror? mirror,
    Map<String, String>? mirrorValues,
  }) : _mirror = mirror ?? const NullMirror(),
       _mirrorValues = <String, String>{...?mirrorValues};

  final SharedPreferences _prefs;
  final LocalMirror _mirror;
  final Map<String, String> _mirrorValues;

  bool get hasFileMirror => _mirror.isEnabled;

  static Future<StorageService> open() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final LocalMirror mirror = createLocalMirror();
    Map<String, String> values = const <String, String>{};
    if (mirror.isEnabled) values = await mirror.readAll();
    return StorageService(prefs, mirror: mirror, mirrorValues: values);
  }

  static const String kSettings = 'gymfi_settings';
  static const String kLogs = 'gymfi_logs';
  static const String kRecipes = 'gymfi_recipes';
  static const String kCustomFoods = 'gymfi_custom_foods';

  /// Frozen records written when a day closes (`lib/models/day_summary.dart`).
  static const String kDaySummaries = 'gymfi_day_summaries';

  /// First date this build started closing days; lets a later open fill gaps.
  static const String kDayCloseStart = 'gymfi_day_close_start';
  static const String kWorkoutSplit = 'gymfi_workout_split';
  static const String kWorkoutLogs = 'gymfi_workout_logs';

  /// `yyyy-MM-dd` → `trained`, `skip`, `sick`, `travel`, `injury` or `rest`.
  /// Days the user marked outside the logged sessions on the Today page.
  static const String kDayMarks = 'gymfi_day_marks';

  /// Which split day each weekday runs (`lib/models/routine.dart`).
  static const String kRoutine = 'gymfi_routine';
  static const String kFavourites = 'gymfi_exercise_favourites';
  static const String kCustomExercises = 'gymfi_custom_exercises';
  static const String kSessionDraft = 'gymfi_session_draft';
  static const String kWeightEntries = 'gymfi_weight_entries';
  static const String kProgressPhotos = 'gymfi_progress_photos';

  /// Deliberately a new key: earlier builds persisted a dark value without the
  /// user ever choosing it, which made a first launch open dark. A missing key
  /// now means light, and an explicit Light/Dark pick in Settings is the only
  /// thing that writes this again.
  static const String kTheme = 'gymfi_theme_v2';
  static const String kAi = 'gymfi_ai';

  /// Saved GymFi AI conversations (`lib/models/ai_chat.dart`).
  static const String kAiChats = 'gymfi_ai_chats';

  /// Food database keys entered in Settings (`lib/models/food_keys.dart`).
  static const String kFoodKeys = 'gymfi_food_keys';

  /// Hand-logged strength PRs (`lib/models/manual_lift.dart`).
  static const String kManualLifts = 'gymfi_strength_lifts';

  /// Answers typed during setup, kept apart from `kSettings` so a draft never
  /// counts as a configured profile (`lib/models/onboarding_draft.dart`).
  static const String kOnboardingDraft = 'gymfi_onboarding_draft';

  /// The vault from just before the last restore, so the action is reversible.
  static const String kPreRestore = 'gymfi_pre_restore_backup';

  /// `snapshot` or `none`. A no-snapshot restore must not expose an older
  /// snapshot after a restart.
  static const String kPreRestoreMarker = 'gymfi_pre_restore_marker';

  /// `yyyy-MM-dd` of the last successful manual export.
  static const String kLastBackup = 'gymfi_last_backup';

  static const List<String> allKeys = <String>[
    kSettings,
    kLogs,
    kRecipes,
    kCustomFoods,
    kDaySummaries,
    kDayCloseStart,
    kWorkoutSplit,
    kWorkoutLogs,
    kDayMarks,
    kRoutine,
    kFavourites,
    kCustomExercises,
    kSessionDraft,
    kWeightEntries,
    kProgressPhotos,
    kTheme,
    kAi,
    kAiChats,
    kFoodKeys,
    kManualLifts,
    kOnboardingDraft,
  ];

  String? read(String key) {
    final String? cached = _prefs.getString(key);
    if (_isUsable(key, cached)) return cached;
    final String? mirrored = _mirrorValues[key];
    if (mirrored != null && mirrored.trim().isNotEmpty) return mirrored;
    return cached;
  }

  /// A missing or corrupt cache value must not hide the folder copy. Plain
  /// values (theme, markers, dates) have no JSON shape to check.
  bool _isUsable(String key, String? value) {
    if (value == null || value.trim().isEmpty) return false;
    if (key == kTheme || key == kPreRestoreMarker || key == kLastBackup) {
      return true;
    }
    final String trimmed = value.trimLeft();
    return trimmed.startsWith('{') || trimmed.startsWith('[');
  }

  /// False when the platform refused the write (for example a full web quota).
  /// The folder mirror is still attempted, so one refused layer does not lose
  /// the value when the other layer works.
  Future<bool> write(String key, String value) async {
    bool saved = false;
    try {
      saved = await _prefs.setString(key, value);
    } catch (_) {
      saved = false;
    }
    await _writeMirror(<String, String>{key: value});
    return saved;
  }

  /// True only when every key was written. If one key is refused, the keys
  /// already written are put back, so a restart cannot see half a vault.
  Future<bool> writeAll(Map<String, String> values) async {
    final Map<String, String?> previous = <String, String?>{
      for (final String key in values.keys) key: _prefs.getString(key),
    };
    final List<String> written = <String>[];
    try {
      for (final MapEntry<String, String> entry in values.entries) {
        final bool ok = await _prefs.setString(entry.key, entry.value);
        if (!ok) {
          await _rollback(written, previous);
          return false;
        }
        written.add(entry.key);
      }
      // The cache holds the new vault. Mirror the same values to the folder;
      // a failed mirror leaves the cache as the working copy, not a lost save.
      await _writeMirror(values);
      return true;
    } catch (_) {
      await _rollback(written, previous);
      return false;
    }
  }

  Future<void> _rollback(
    List<String> written,
    Map<String, String?> previous,
  ) async {
    for (final String key in written.reversed) {
      final String? old = previous[key];
      try {
        if (old == null) {
          await _prefs.remove(key);
        } else {
          await _prefs.setString(key, old);
        }
      } catch (_) {
        // Best effort: the caller still reports the failed save.
      }
    }
  }

  Future<void> _writeMirror(Map<String, String> values) async {
    if (!_mirror.isEnabled) return;
    for (final MapEntry<String, String> entry in values.entries) {
      final bool ok = await _mirror.write(entry.key, entry.value);
      if (ok) {
        _mirrorValues[entry.key] = entry.value;
      } else {
        _mirrorValues.remove(entry.key);
      }
    }
  }

  Future<void> clear() async {
    for (final String key in allKeys) {
      await _prefs.remove(key);
    }
    await _prefs.remove(kPreRestore);
    await _prefs.remove(kPreRestoreMarker);
    await _prefs.remove(kLastBackup);
    _mirrorValues.clear();
    await _mirror.clear();
  }
}
