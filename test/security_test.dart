// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/ai/ai_prompt.dart';
import 'package:gymfi_flutter/models/ai_config.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/app_backup.dart';
import 'package:gymfi_flutter/models/food_keys.dart';
import 'package:gymfi_flutter/services/key_vault.dart';
import 'package:gymfi_flutter/services/storage_service.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('AI and food keys stay out of preferences and backups', () async {
    final MemoryKeyVault vault = MemoryKeyVault();
    final AppState state = await AppState.bootstrap(vault: vault);

    await state.saveAiConfig(
      const AiConfig(geminiKey: 'gemini-secret', groqKey: 'groq-secret'),
    );
    await state.saveFoodKeys(
      const FoodKeys(usda: 'usda-secret', spoonacular: 'spoon-secret'),
    );
    await state.persistNow();

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String ai = prefs.getString(StorageService.kAi) ?? '';
    final String food = prefs.getString(StorageService.kFoodKeys) ?? '';
    expect(ai, isNot(contains('gemini-secret')));
    expect(ai, isNot(contains('groq-secret')));
    expect(food, isNot(contains('usda-secret')));
    expect(food, isNot(contains('spoon-secret')));

    expect(vault.values[VaultKeys.aiGemini], 'gemini-secret');
    expect(vault.values[VaultKeys.aiGroq], 'groq-secret');
    expect(vault.values[VaultKeys.foodUsda], 'usda-secret');
    expect(vault.values[VaultKeys.foodSpoonacular], 'spoon-secret');

    final AppBackup backup = await state.buildBackup();
    final String packed = jsonEncode(backup.toJson());
    expect(packed, isNot(contains('gemini-secret')));
    expect(packed, isNot(contains('groq-secret')));
    expect(packed, isNot(contains('usda-secret')));
    expect(packed, isNot(contains('spoon-secret')));
  });

  test('meal names leave the device only for a food question', () async {
    final AppState state = await AppState.bootstrap();
    state.logs = <FoodEntry>[
      FoodEntry(
        id: 'private-meal',
        name: 'Private oats',
        calories: 150,
        protein: 5,
        carbs: 20,
        fats: 3,
        sodium: 1,
        amount: 100,
        amountType: 'grams',
        timestamp: DateTime.now().millisecondsSinceEpoch,
      ),
    ];

    final String greeting = buildAiSystemPrompt(state, 'Hello there');
    expect(greeting, isNot(contains('Private oats')));
    expect(greeting, isNot(contains('private-meal')));

    final String diary = buildAiSystemPrompt(state, 'How many calories today?');
    expect(diary, contains('Private oats'));
    expect(diary, contains('private-meal'));
  });

  test('the old xAI key is deleted, never used as a Groq key', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      StorageService.kAi: jsonEncode(<String, dynamic>{
        'grokKey': 'plain-xai-secret',
      }),
    });
    final MemoryKeyVault vault = MemoryKeyVault(<String, String>{
      VaultKeys.aiGrokLegacy: 'vault-xai-secret',
    });
    final AppState state = await AppState.bootstrap(vault: vault);

    expect(state.aiConfig.groqKey, isEmpty);
    expect(state.aiConfig.hasGroq, isFalse);
    expect(vault.values.containsKey(VaultKeys.aiGrokLegacy), isFalse);

    await state.persistNow();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String ai = prefs.getString(StorageService.kAi) ?? '';
    expect(ai, isNot(contains('plain-xai-secret')));
    expect(ai, isNot(contains('grokKey')));
  });

  test(
    'a legacy plaintext key moves to the vault and leaves preferences',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageService.kAi: jsonEncode(
          const AiConfig(geminiKey: 'legacy-gemini').toJson(),
        ),
        StorageService.kFoodKeys: jsonEncode(
          const FoodKeys(usda: 'legacy-usda').toJson(),
        ),
      });
      final MemoryKeyVault vault = MemoryKeyVault();
      final AppState state = await AppState.bootstrap(vault: vault);

      expect(vault.values[VaultKeys.aiGemini], 'legacy-gemini');
      expect(vault.values[VaultKeys.foodUsda], 'legacy-usda');
      expect(state.aiConfig.geminiKey, 'legacy-gemini');
      expect(state.foodKeys.usda, 'legacy-usda');

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(StorageService.kAi) ?? '',
        isNot(contains('legacy-gemini')),
      );
      expect(
        prefs.getString(StorageService.kFoodKeys) ?? '',
        isNot(contains('legacy-usda')),
      );
    },
  );
}
