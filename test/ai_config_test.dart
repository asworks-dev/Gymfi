// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/models/ai_config.dart';
import 'package:gymfi_flutter/models/app_backup.dart';
import 'package:gymfi_flutter/services/key_vault.dart';
import 'package:gymfi_flutter/services/storage_service.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('AiConfig', () {
    test('uses the stable latest aliases by default', () {
      const AiConfig config = AiConfig();
      expect(config.geminiModelOrDefault, 'gemini-flash-lite-latest');
      expect(config.groqModelOrDefault, 'openai/gpt-oss-120b');
      expect(config.hasAny, isFalse);
    });

    test('Gemini runs first when both keys exist and Groq is the fallback', () {
      const AiConfig both = AiConfig(geminiKey: 'g', groqKey: 'x');
      expect(both.primaryProvider, 'gemini');
      expect(both.fallbackProvider, 'groq');
      expect(both.activeProvider, 'gemini');
    });

    test('a Groq-only setup never asks for Gemini', () {
      const AiConfig grokOnly = AiConfig(groqKey: 'x');
      expect(grokOnly.primaryProvider, 'groq');
      expect(grokOnly.fallbackProvider, isNull);
    });

    test('a Gemini-only setup has no fallback', () {
      const AiConfig geminiOnly = AiConfig(geminiKey: 'g');
      expect(geminiOnly.primaryProvider, 'gemini');
      expect(geminiOnly.fallbackProvider, isNull);
    });

    test('round-trips through JSON without a manual provider field', () {
      const AiConfig config = AiConfig(
        geminiKey: 'gem',
        groqKey: 'xai',
        geminiModel: 'gemini-3.5-flash-lite',
        groqModel: 'openai/gpt-oss-120b',
      );
      final AiConfig copy = AiConfig.fromJson(
        jsonDecode(jsonEncode(config.toJson())) as Map<String, dynamic>,
      );
      expect(copy.geminiKey, 'gem');
      expect(copy.groqKey, 'xai');
      expect(copy.geminiModel, 'gemini-3.5-flash-lite');
      expect(copy.groqModel, 'openai/gpt-oss-120b');
      expect(copy.toJson().containsKey('provider'), isFalse);
    });

    test('a preferred provider wins only while its key exists', () {
      const AiConfig groqFirst = AiConfig(
        geminiKey: 'g',
        groqKey: 'x',
        preferredProvider: 'groq',
      );
      expect(groqFirst.primaryProvider, 'groq');
      expect(groqFirst.fallbackProvider, 'gemini');
      expect(AiConfig.fromJson(groqFirst.toJson()).preferredProvider, 'groq');

      final AiConfig withoutGroq = groqFirst.copyWith(groqKey: '');
      expect(withoutGroq.primaryProvider, 'gemini');
      expect(withoutGroq.fallbackProvider, isNull);

      const AiConfig geminiFirst = AiConfig(
        geminiKey: 'g',
        groqKey: 'x',
        preferredProvider: 'gemini',
      );
      expect(geminiFirst.primaryProvider, 'gemini');
      expect(geminiFirst.fallbackProvider, 'groq');

      const AiConfig unknown = AiConfig(
        geminiKey: 'g',
        groqKey: 'x',
        preferredProvider: 'other',
      );
      expect(unknown.primaryProvider, 'gemini');
    });

    test('empty JSON keeps the defaults', () {
      final AiConfig config = AiConfig.fromJson(<String, dynamic>{});
      expect(config.geminiModel, AiConfig.defaultGeminiModel);
      expect(config.groqModel, AiConfig.defaultGroqModel);
    });

    test('an old xAI key is ignored, never sent to Groq', () {
      final AiConfig config = AiConfig.fromJson(<String, dynamic>{
        'grokKey': 'xai-secret',
        'provider': 'grok',
      });
      expect(config.groqKey, isEmpty);
      expect(config.hasGroq, isFalse);
      expect(config.primaryProvider, 'gemini');
    });

    test('an old grok preference maps to groq when a Groq key exists', () {
      final AiConfig config = AiConfig.fromJson(<String, dynamic>{
        'groqKey': 'gsk_test',
        'preferredProvider': 'grok',
      });
      expect(config.preferredProvider, 'groq');
      expect(config.primaryProvider, 'groq');
    });
  });

  group('storage', () {
    test('keys persist locally and reload', () async {
      final MemoryKeyVault vault = MemoryKeyVault();
      final AppState state = await AppState.bootstrap(vault: vault);
      state.saveAiConfig(
        const AiConfig(geminiKey: 'secret-gem', groqKey: 'secret-grok'),
      );
      await Future<void>.delayed(Duration.zero);
      await state.persistNow();

      final AppState reloaded = await AppState.bootstrap(vault: vault);
      expect(reloaded.aiConfig.geminiKey, 'secret-gem');
      expect(reloaded.aiConfig.groqKey, 'secret-grok');
      expect(reloaded.aiConfig.primaryProvider, 'gemini');
      expect(reloaded.aiConfig.fallbackProvider, 'groq');
    });

    test('the chosen provider and model survive a restart', () async {
      final MemoryKeyVault vault = MemoryKeyVault();
      final AppState state = await AppState.bootstrap(vault: vault);
      await state.saveAiConfig(
        const AiConfig(
          geminiKey: 'g',
          groqKey: 'q',
          geminiModel: 'gemini-3.5-flash-lite',
          groqModel: 'qwen/qwen3.8-27b',
          preferredProvider: 'groq',
        ),
      );
      await state.persistNow();

      final AppState reloaded = await AppState.bootstrap(vault: vault);
      expect(reloaded.aiConfig.preferredProvider, 'groq');
      expect(reloaded.aiConfig.primaryProvider, 'groq');
      expect(reloaded.aiConfig.groqModel, 'qwen/qwen3.8-27b');
      expect(reloaded.aiConfig.geminiModel, 'gemini-3.5-flash-lite');
      expect(reloaded.aiConfig.groqKey, 'q');
    });

    test('the default config is still written so every key exists', () async {
      final AppState state = await AppState.bootstrap();
      await state.persistNow();
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(StorageService.kAi), isNotNull);
    });

    test('keys never appear in a backup', () async {
      final AppState state = await AppState.bootstrap();
      state.saveAiConfig(
        const AiConfig(geminiKey: 'secret-gem', groqKey: 'secret-grok'),
      );
      final AppBackup backup = await state.buildBackup();
      final String encoded = jsonEncode(backup.toJson());
      expect(encoded.contains('secret-gem'), isFalse);
      expect(encoded.contains('secret-grok'), isFalse);
      expect(encoded.contains('geminiKey'), isFalse);
    });
  });
}
