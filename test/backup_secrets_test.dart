// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/models/ai_config.dart';
import 'package:gymfi_flutter/models/app_backup.dart';
import 'package:gymfi_flutter/models/backup_secrets.dart';
import 'package:gymfi_flutter/models/custom_food.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/food_keys.dart';
import 'package:gymfi_flutter/models/progress_photo.dart';
import 'package:gymfi_flutter/models/user_settings.dart';
import 'package:gymfi_flutter/models/weight_entry.dart';
import 'package:gymfi_flutter/models/workout.dart';
import 'package:gymfi_flutter/services/backup_service.dart';
import 'package:gymfi_flutter/services/key_vault.dart';
import 'package:gymfi_flutter/services/photo_store.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _photo = 'data:image/jpeg;base64,UEhPVE8=';

AppBackup _backup({String imageUrl = _photo}) => AppBackup(
  timestamp: '2026-12-13T12:00:00.000',
  settings: const UserSettings(name: 'Ardit'),
  logs: const <FoodEntry>[],
  customFoods: const <CustomFood>[],
  workoutSplit: WorkoutSplit.initial,
  workoutLogs: const <WorkoutLog>[],
  weightEntries: const <WeightEntry>[],
  progressPhotos: <ProgressPhoto>[
    ProgressPhoto(
      id: 'p1',
      date: '2026-12-13',
      imageUrl: imageUrl,
      note: 'Front',
    ),
  ],
);

const BackupSecrets _keys = BackupSecrets(
  gemini: 'gemini-secret-1234',
  groq: 'groq-secret-5678',
  usda: 'usda-secret-9999',
  spoonacular: 'spoon-secret-0000',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('backup API keys', () {
    test('a normal ZIP has no .env and no key material', () {
      const BackupService service = BackupService();
      final Uint8List zip = service.encodeArchive(_backup());
      final Archive archive = ZipDecoder().decodeBytes(zip, verify: true);

      expect(archive.findFile(BackupService.envEntry), isNull);
      final String json = utf8.decode(
        archive.findFile(BackupService.jsonEntry)!.readBytes()!,
      );
      expect(json.contains('gemini-secret'), isFalse);
      expect(json.contains('apiKey'), isFalse);
    });

    test('the opt-in .env holds every key and a checksum', () {
      const BackupService service = BackupService();
      final Uint8List zip = service.encodeArchive(_backup(), secrets: _keys);
      final Archive archive = ZipDecoder().decodeBytes(zip, verify: true);

      final ArchiveFile env = archive.findFile(BackupService.envEntry)!;
      final String body = utf8.decode(env.readBytes()!);
      expect(body, contains('GEMINI_API_KEY=gemini-secret-1234'));
      expect(body, contains('GROQ_API_KEY=groq-secret-5678'));
      expect(body, contains('USDA_API_KEY=usda-secret-9999'));
      expect(body, contains('SPOONACULAR_API_KEY=spoon-secret-0000'));
      expect(body, contains('PLAIN TEXT'));

      final Map<String, dynamic> checksums = jsonDecode(
        utf8.decode(
          archive.findFile(BackupService.checksumEntry)!.readBytes()!,
        ),
      ) as Map<String, dynamic>;
      expect(checksums.containsKey(BackupService.envEntry), isTrue);

      final String json = utf8.decode(
        archive.findFile(BackupService.jsonEntry)!.readBytes()!,
      );
      expect(json.contains('gemini-secret'), isFalse);
      expect(json.contains('groq-secret'), isFalse);
    });

    test('a ZIP round-trip returns the keys separately from backup.json', () {
      const BackupService service = BackupService();
      final AppBackup decoded = service.decodeArchive(
        service.encodeArchive(_backup(), secrets: _keys),
      );

      expect(decoded.secrets.gemini, 'gemini-secret-1234');
      expect(decoded.secrets.groq, 'groq-secret-5678');
      expect(decoded.secrets.usda, 'usda-secret-9999');
      expect(decoded.secrets.spoonacular, 'spoon-secret-0000');
      expect(decoded.secrets.count, 4);
    });

    test('a normal ZIP decodes with no keys', () {
      const BackupService service = BackupService();
      final AppBackup decoded = service.decodeArchive(
        service.encodeArchive(_backup()),
      );
      expect(decoded.secrets.isEmpty, isTrue);
    });

    test('a hand-edited JSON file cannot inject keys', () {
      const BackupService service = BackupService();
      final Map<String, dynamic> raw = _backup().toJson()
        ..['secrets'] = <String, dynamic>{'gemini': 'injected'}
        ..['apiKeys'] = <String, dynamic>{'groq': 'injected'};
      final AppBackup decoded = service.decode(jsonEncode(raw));
      expect(decoded.secrets.isEmpty, isTrue);
    });

    test('the env parser ignores comments and unknown names', () {
      final BackupSecrets keys = BackupSecrets.fromEnv('''
# comment
UNKNOWN_KEY=nope
GEMINI_API_KEY="two words"
GROQ_API_KEY=abc=def
''');
      expect(keys.gemini, 'two words');
      expect(keys.groq, 'abc=def');
      expect(keys.usda, isEmpty);
      expect(keys.count, 2);
    });
  });

  group('photo retention', () {
    test('a photo record with no image file stays in the ZIP', () {
      const BackupService service = BackupService();
      final AppBackup decoded = service.decodeArchive(
        service.encodeArchive(_backup(imageUrl: '')),
      );
      expect(decoded.progressPhotos, hasLength(1));
      expect(decoded.progressPhotos.single.id, 'p1');
      expect(decoded.progressPhotos.single.note, 'Front');
      expect(decoded.progressPhotos.single.imageUrl, isEmpty);
    });

    test('a real stored photo survives toDataUrl and back', () async {
      final Directory folder = await Directory.systemTemp.createTemp(
        'gymfi-photo-',
      );
      addTearDown(() => folder.delete(recursive: true));
      final PhotoStore store = PhotoStore(baseFolder: folder);
      final Uint8List original = Uint8List.fromList(<int>[1, 2, 3, 4, 5]);
      final String ref = await store.store(original, 'jpg');
      expect(File(ref).existsSync(), isTrue);

      final String portable = await store.toDataUrl(ref);
      expect(portable, startsWith('data:image/jpeg;base64,'));
      final String restored = await store.fromDataUrl(portable);
      expect(File(restored).existsSync(), isTrue);
      expect(await File(restored).readAsBytes(), original);
    });

    test('a missing photo file returns an empty portable reference', () async {
      final Directory folder = await Directory.systemTemp.createTemp(
        'gymfi-photo-',
      );
      addTearDown(() => folder.delete(recursive: true));
      final PhotoStore store = PhotoStore(baseFolder: folder);
      expect(
        await store.toDataUrl(
          '${folder.path}${Platform.pathSeparator}gone.jpg',
        ),
        isEmpty,
      );
    });
  });

  group('key restore', () {
    test('applies imported keys and keeps other saved keys', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MemoryKeyVault vault = MemoryKeyVault();
      final AppState state = await AppState.bootstrap(vault: vault);
      await state.saveAiConfig(
        const AiConfig(geminiKey: 'old-gemini', groqKey: 'old-groq'),
      );
      await state.saveFoodKeys(const FoodKeys(usda: 'old-usda'));

      final bool ok = await state.applyBackupSecrets(
        const BackupSecrets(gemini: 'new-gemini', spoonacular: 'new-spoon'),
      );

      expect(ok, isTrue);
      expect(state.aiConfig.geminiKey, 'new-gemini');
      expect(state.aiConfig.groqKey, 'old-groq');
      expect(state.foodKeys.usda, 'old-usda');
      expect(state.foodKeys.spoonacular, 'new-spoon');
      expect(vault.values[VaultKeys.aiGemini], 'new-gemini');
      expect(vault.values[VaultKeys.foodSpoonacular], 'new-spoon');
    });
  });

  test('retired Gemini models move to Flash-Lite', () {
    expect(
      AiConfig.fromJson(<String, dynamic>{'geminiModel': 'gemini-2.5-flash'})
          .geminiModel,
      'gemini-flash-lite-latest',
    );
    expect(
      AiConfig.fromJson(<String, dynamic>{'geminiModel': 'gemini-3.8-flash'})
          .geminiModel,
      'gemini-3.8-flash',
    );
  });
}
