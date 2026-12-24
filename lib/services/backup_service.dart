// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../models/ai_chat.dart';
import '../models/app_backup.dart';
import '../models/backup_secrets.dart';
import '../models/catalog_exercise.dart';
import '../models/custom_food.dart';
import '../models/food_entry.dart';
import '../models/json_helpers.dart';
import '../models/manual_lift.dart';
import '../models/progress_photo.dart';
import '../models/recipe.dart';
import '../models/weight_entry.dart';
import '../models/workout.dart';

/// Backups are ZIP archives with this layout:
///
/// ```text
/// backup.json
/// checksums.json
/// media/profile-0.jpg
/// media/banner-1.jpg
/// media/photo-2.jpg
/// media/demo-3.mp4
/// ```
///
/// `backup.json` holds every personal field but no images. A data URL in the
/// live vault is stored once under `media/` and replaced by its path. The same
/// data URL used by two exercises is therefore stored once.
///
/// An old single-file JSON export still imports. A file from a future version
/// is rejected.
class BackupService {
  const BackupService();

  static const String jsonEntry = 'backup.json';
  static const String checksumEntry = 'checksums.json';
  static const String envEntry = BackupSecrets.entryName;
  static const String mediaPrefix = 'media/';
  static const int maxMediaBytes = 128 * 1024 * 1024;
  static const int maxArchiveBytes = 512 * 1024 * 1024;

  static const JsonEncoder _encoder = JsonEncoder();
  static const JsonDecoder _decoder = JsonDecoder();

  /// Legacy single-file JSON. Kept for old files and for focused tests.
  String encode(AppBackup backup) => _encoder.convert(backup.toJson());

  AppBackup decode(String raw) {
    final Object? decoded = _decoder.convert(raw);
    final Map<String, dynamic> map = jMap(decoded);
    final bool hasHeader =
        map['version'] is String && map['timestamp'] is String;
    final bool hasSettings = map['settings'] is Map;
    final bool hasSplit = map['workoutSplit'] is Map;
    if (map.isEmpty || !hasHeader || !hasSettings || !hasSplit) {
      throw const FormatException('Not a GymFi backup');
    }
    final String version = map['version'] as String;
    final List<String> parts = version.split('.');
    final int? major = int.tryParse(parts.first);
    final int minor = parts.length > 1 ? int.tryParse(parts[1]) ?? -1 : 0;
    if (major != null && (major > 1 || (major == 1 && minor > 1))) {
      throw FormatException(
        'This backup was made by a newer GymFi (version $version). Update the app and try again.',
      );
    }
    if (major != 1 || minor < 0) {
      throw FormatException(
        'Backup version $version is not supported by this app.',
      );
    }
    final AppBackup backup = AppBackup.fromJson(map);
    _validateCounts(map, backup);
    _validateIds(backup);
    _validateValues(backup);
    return backup;
  }

  static void _validateCounts(Map<String, dynamic> raw, AppBackup backup) {
    if (raw['counts'] is! Map) return;
    final Map<String, dynamic> counts = jMap(raw['counts']);
    final Map<String, int> actual = <String, int>{
      'logs': backup.logs.length,
      'customFoods': backup.customFoods.length,
      'workoutLogs': backup.workoutLogs.length,
      'weightEntries': backup.weightEntries.length,
      'progressPhotos': backup.progressPhotos.length,
      'recipes': backup.recipes.length,
      'manualLifts': backup.manualLifts.length,
      'customExercises': backup.customExercises.length,
      'aiChats': backup.aiChats.length,
    };
    for (final MapEntry<String, int> entry in actual.entries) {
      final Object? expected = counts[entry.key];
      if (expected is int && expected != entry.value) {
        throw FormatException(
          'The backup is incomplete: ${entry.key} has ${entry.value} of $expected items',
        );
      }
    }
  }

  static void _validateIds(AppBackup backup) {
    void unique(Iterable<String> ids, String label) {
      final Set<String> seen = <String>{};
      for (final String id in ids) {
        if (id.isEmpty) continue;
        if (!seen.add(id)) {
          throw FormatException('Duplicate $label id in the backup');
        }
      }
    }

    unique(backup.logs.map((FoodEntry entry) => entry.id), 'meal');
    unique(backup.customFoods.map((CustomFood food) => food.id), 'vault food');
    unique(backup.workoutLogs.map((WorkoutLog log) => log.id), 'workout');
    unique(
      backup.weightEntries.map((WeightEntry entry) => entry.id),
      'weigh-in',
    );
    unique(
      backup.progressPhotos.map((ProgressPhoto photo) => photo.id),
      'photo',
    );
    unique(backup.customExercises.map((CatalogExercise e) => e.id), 'exercise');
    unique(backup.aiChats.map((AiChat chat) => chat.id), 'chat');
    unique(backup.manualLifts.map((ManualLift lift) => lift.id), 'lift');
    unique(backup.recipes.map((Recipe recipe) => recipe.id), 'recipe');
  }

  static void _validateValues(AppBackup backup) {
    void finite(num value, String label, {num min = 0, num max = 1000000}) {
      if (!value.isFinite || value < min || value > max) {
        throw FormatException('Invalid $label in the backup');
      }
    }

    void date(String value, String label) {
      if (value.isEmpty) return;
      if (!RegExp(r'^\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$')
          .hasMatch(value)) {
        throw FormatException('Invalid $label date in the backup');
      }
      final DateTime? parsed = DateTime.tryParse(value);
      final String normalized = parsed == null
          ? ''
          : '${parsed.year.toString().padLeft(4, '0')}-'
                '${parsed.month.toString().padLeft(2, '0')}-'
                '${parsed.day.toString().padLeft(2, '0')}';
      if (normalized != value) {
        throw FormatException('Invalid $label date in the backup');
      }
    }

    finite(backup.settings.age, 'age', max: 130);
    finite(backup.settings.heightCm, 'height', max: 300);
    finite(backup.settings.weightKg, 'weight', max: 1000);
    for (final FoodEntry entry in backup.logs) {
      finite(entry.calories, 'calorie');
      finite(entry.protein, 'protein');
      finite(entry.carbs, 'carbs');
      finite(entry.fats, 'fat');
      finite(entry.sodium, 'sodium');
      finite(entry.amount, 'amount');
    }
    for (final WeightEntry entry in backup.weightEntries) {
      finite(entry.weight, 'weigh-in', min: 1, max: 1000);
      date(entry.date, 'weigh-in');
    }
    for (final ProgressPhoto photo in backup.progressPhotos) {
      date(photo.date, 'photo');
      _validateMedia(photo.imageUrl);
    }
    for (final WorkoutLog log in backup.workoutLogs) {
      date(log.date, 'workout');
    }
    for (final CustomFood food in backup.customFoods) {
      finite(food.calories, 'vault calorie');
      finite(food.protein, 'vault protein');
      finite(food.carbs, 'vault carb');
      finite(food.fats, 'vault fat');
    }
    _validateMedia(backup.settings.photo);
    _validateMedia(backup.settings.banner);
  }

  static void _validateMedia(String ref) {
    if (!ref.startsWith('data:')) return;
    if (ref.length > maxMediaBytes * 4 ~/ 3 + 256) {
      throw const FormatException('A media file is too large for a backup');
    }
  }

  /// Builds the portable ZIP. Every image or video data URL becomes one file
  /// under `media/`; HTTP links stay as links.
  ///
  /// [secrets] is empty by default. A non-empty value adds a plain-text `.env`
  /// at the root and includes it in the checksum list. `backup.json` never
  /// contains a key.
  Uint8List encodeArchive(
    AppBackup backup, {
    BackupSecrets secrets = const BackupSecrets(),
  }) {
    final _MediaCollector collector = _MediaCollector();
    final AppBackup portable = backup.mapMedia(collector.add);
    final Uint8List jsonBytes = Uint8List.fromList(
      utf8.encode(_encoder.convert(portable.toJson())),
    );
    final Uint8List? envBytes = secrets.isEmpty
        ? null
        : Uint8List.fromList(utf8.encode(secrets.toEnv()));
    final Map<String, String> checksums = <String, String>{
      jsonEntry: sha256.convert(jsonBytes).toString(),
      ...collector.checksums,
      if (envBytes != null) envEntry: sha256.convert(envBytes).toString(),
    };
    final Archive archive = Archive()
      ..addFile(ArchiveFile.bytes(jsonEntry, jsonBytes))
      ..addFile(ArchiveFile.string(checksumEntry, _encoder.convert(checksums)));
    for (final MapEntry<String, Uint8List> entry in collector.files.entries) {
      final ArchiveFile file = ArchiveFile.bytes(entry.key, entry.value)
        ..compression = CompressionType.none;
      archive.addFile(file);
    }
    if (envBytes != null) {
      archive.addFile(
        ArchiveFile.bytes(envEntry, envBytes)
          ..compression = CompressionType.none,
      );
    }
    return ZipEncoder().encodeBytes(archive);
  }

  /// Reads a ZIP or an old JSON backup. ZIP media is turned back into data
  /// URLs, so the existing restore path writes local files as usual.
  AppBackup decodeArchive(Uint8List bytes) {
    if (bytes.length > maxArchiveBytes) {
      throw const FormatException('This backup is too large to open');
    }
    final Archive archive = ZipDecoder().decodeBytes(
      bytes,
      verify: true,
      throwOnError: true,
    );
    final ArchiveFile? jsonEntryFile = archive.findFile(jsonEntry);
    if (jsonEntryFile == null) {
      throw const FormatException('The ZIP has no backup.json');
    }
    final Uint8List? jsonBytes = jsonEntryFile.readBytes();
    if (jsonBytes == null || jsonBytes.isEmpty) {
      throw const FormatException('The ZIP backup is empty');
    }
    final Map<String, String> checksums = <String, String>{};
    final ArchiveFile? checksumFile = archive.findFile(checksumEntry);
    if (checksumFile != null) {
      final Object? raw = _decoder.convert(
        utf8.decode(checksumFile.readBytes() ?? const <int>[]),
      );
      for (final MapEntry<String, dynamic> entry in jMap(raw).entries) {
        if (entry.value is String) checksums[entry.key] = entry.value as String;
      }
      final String? expected = checksums[jsonEntry];
      if (expected == null ||
          expected != sha256.convert(jsonBytes).toString()) {
        throw const FormatException(
          'The backup file failed its integrity check',
        );
      }
    }
    final AppBackup backup = decode(utf8.decode(jsonBytes));

    // The optional `.env` is the only place a ZIP may hold keys. Validate it
    // before it is attached to the backup, and never accept an unlisted file
    // when this archive has a checksum list.
    BackupSecrets secrets = const BackupSecrets();
    final ArchiveFile? envFile = archive.findFile(envEntry);
    if (envFile != null) {
      final Uint8List? envBytes = envFile.readBytes();
      if (envBytes != null && envBytes.isNotEmpty) {
        if (envBytes.length > 128 * 1024) {
          throw const FormatException('The API key file is too large');
        }
        final String? expected = checksums[envEntry];
        if (checksums.isNotEmpty &&
            (expected == null ||
                expected != sha256.convert(envBytes).toString())) {
          throw const FormatException(
            'The API key file failed its integrity check',
          );
        }
        secrets = BackupSecrets.fromEnv(
          utf8.decode(envBytes, allowMalformed: true),
        );
      }
    }

    final Map<String, String> resolved = <String, String>{};
    String resolve(String ref) {
      if (ref.isEmpty || ref.startsWith('http') || ref.startsWith('data:')) {
        return ref;
      }
      if (!ref.startsWith(mediaPrefix) ||
          ref.contains('..') ||
          ref.contains('\\')) {
        throw FormatException('Invalid media path: $ref');
      }
      final String? cached = resolved[ref];
      if (cached != null) return cached;
      final ArchiveFile? file = archive.findFile(ref);
      if (file == null) {
        throw FormatException('The ZIP is missing $ref');
      }
      final Uint8List? mediaBytes = file.readBytes();
      if (mediaBytes == null || mediaBytes.isEmpty) {
        throw FormatException('The ZIP media is empty: $ref');
      }
      if (mediaBytes.length > maxMediaBytes) {
        throw FormatException('The media is too large: $ref');
      }
      final String? expected = checksums[ref];
      if (checksums.isNotEmpty &&
          (expected == null ||
              expected != sha256.convert(mediaBytes).toString())) {
        throw FormatException('The media failed its integrity check: $ref');
      }
      final String value =
          'data:${_MediaCollector._mimeOfPath(ref)};base64,${base64Encode(mediaBytes)}';
      resolved[ref] = value;
      return value;
    }

    return backup.mapMedia(resolve).withSecrets(secrets);
  }

  bool isArchive(Uint8List bytes) {
    if (bytes.length < 4) return false;
    return bytes[0] == 0x50 &&
        bytes[1] == 0x4B &&
        (bytes[2] == 0x03 || bytes[2] == 0x05) &&
        (bytes[3] == 0x04 || bytes[3] == 0x06);
  }

  /// Saves Google-free ZIP bytes through the platform picker.
  Future<bool> saveArchive(Uint8List bytes, String fileName) async {
    final Uri? target = await FilePicker.saveFile(
      dialogTitle: 'Save GymFi backup',
      fileName: fileName,
      bytes: bytes,
      mimeType: 'application/zip',
    );
    if (kIsWeb) return true; // A browser download cannot report a path.
    return target != null;
  }

  /// Legacy JSON save, kept for callers that still need a single file.
  Future<bool> saveToFile(AppBackup backup, String fileName) async {
    final Uint8List bytes = Uint8List.fromList(utf8.encode(encode(backup)));
    final Uri? target = await FilePicker.saveFile(
      dialogTitle: 'Save GymFi backup',
      fileName: fileName,
      bytes: bytes,
      mimeType: 'application/json',
    );
    if (kIsWeb) return true;
    return target != null;
  }

  Future<AppBackup?> pickBackup() async {
    final List<PlatformFile> files = await FilePicker.pickFiles(
      dialogTitle: 'Restore GymFi backup',
      type: FileType.custom,
      allowedExtensions: <String>['zip', 'json'],
    );
    if (files.isEmpty) return null;
    final Uint8List bytes = await files.first.readAsBytes();
    if (bytes.isEmpty) return null;
    if (isArchive(bytes)) return decodeArchive(bytes);
    return decode(utf8.decode(bytes));
  }
}

class _MediaCollector {
  final Map<String, Uint8List> files = <String, Uint8List>{};
  final Map<String, String> checksums = <String, String>{};
  final Map<String, String> _paths = <String, String>{};
  int _next = 0;

  String add(String ref) {
    if (ref.isEmpty ||
        ref.startsWith('http') ||
        ref.startsWith(BackupService.mediaPrefix)) {
      return ref;
    }
    if (!ref.startsWith('data:')) {
      throw const FormatException(
        'A backup can only hold embedded or remote media',
      );
    }
    final String? known = _paths[ref];
    if (known != null) return known;
    final int comma = ref.indexOf(',');
    if (comma < 0) throw const FormatException('A media data URL is invalid');
    final String header = ref.substring(5, comma);
    final String mime = header.split(';').first.toLowerCase();
    final Uint8List bytes = base64Decode(ref.substring(comma + 1));
    if (bytes.isEmpty) throw const FormatException('A media file is empty');
    if (bytes.length > BackupService.maxMediaBytes) {
      throw const FormatException('A media file is too large for a backup');
    }
    final String path =
        '${BackupService.mediaPrefix}${_kindOf(mime)}-${_next++}.${_extensionOfMime(mime)}';
    _paths[ref] = path;
    files[path] = bytes;
    checksums[path] = sha256.convert(bytes).toString();
    return path;
  }

  static String _kindOf(String mime) =>
      mime.startsWith('video/') ? 'demo' : 'image';

  static String _extensionOfMime(String mime) => switch (mime) {
    'image/png' => 'png',
    'image/gif' => 'gif',
    'image/webp' => 'webp',
    'image/svg+xml' => 'svg',
    'image/heic' => 'heic',
    'image/heif' => 'heif',
    'video/mp4' => 'mp4',
    'video/quicktime' => 'mov',
    'video/x-m4v' => 'm4v',
    'video/webm' => 'webm',
    'image/jpeg' => 'jpg',
    _ => 'bin',
  };

  static String _mimeOfPath(String path) {
    final String extension = path.split('.').last.toLowerCase();
    return switch (extension) {
      'png' => 'image/png',
      'gif' => 'image/gif',
      'webp' => 'image/webp',
      'svg' => 'image/svg+xml',
      'heic' => 'image/heic',
      'heif' => 'image/heif',
      'mp4' => 'video/mp4',
      'mov' => 'video/quicktime',
      'm4v' => 'video/x-m4v',
      'webm' => 'video/webm',
      'jpg' || 'jpeg' => 'image/jpeg',
      _ => 'application/octet-stream',
    };
  }
}
