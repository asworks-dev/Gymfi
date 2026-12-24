// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'json_helpers.dart';

/// User-supplied AI provider settings (Settings → AI).
///
/// Both providers are optional. Keys live only in the secure vault, are never
/// logged, and are absent from `backup.json`. A ZIP export can add them as a
/// separate, opt-in plain-text `.env`.
///
/// Routing is automatic:
/// * both keys  → Gemini first, Groq is retried only if Gemini fails;
/// * Groq only  → Groq is the assistant;
/// * Gemini only → Gemini is the assistant.
class AiConfig {
  const AiConfig({
    this.geminiKey = '',
    this.groqKey = '',
    this.geminiModel = defaultGeminiModel,
    this.groqModel = defaultGroqModel,
    this.webSearch = true,
    this.preferredProvider = '',
  });

  /// Google's hot-swapped Flash-Lite alias. Lite has the largest free-tier
  /// request allowance and enough tool calling for this app. The alias follows
  /// Google's current Lite release, so it does not break when the model number
  /// changes.
  static const String defaultGeminiModel = 'gemini-flash-lite-latest';

  /// Groq's current general-purpose production model. Groq retires models
  /// often, so the picker also reads the live `/models` list for the key.
  static const String defaultGroqModel = 'openai/gpt-oss-120b';

  /// Built-in fallback when `/models` cannot be reached. The live list wins.
  static const List<String> fallbackGroqModels = <String>[
    'openai/gpt-oss-120b',
    'openai/gpt-oss-20b',
    'qwen/qwen3.8-27b',
  ];

  /// Gemini does not expose a stable free/paid flag. These are the current
  /// free Flash-Lite and Flash aliases; a custom id can still be typed in the
  /// key sheet. The retired 2.5 and 2.0 ids are intentionally absent.
  static const List<String> geminiModels = <String>[
    'gemini-flash-lite-latest',
    'gemini-3.5-flash-lite',
    'gemini-3.1-flash-lite',
    'gemini-3.8-flash',
  ];

  /// Old defaults and retired ids are moved to Flash-Lite on load. A custom,
  /// current id is kept exactly as the user typed it.
  static const Set<String> retiredGeminiModels = <String>{
    'gemini-flash-latest',
    'gemini-2.5-flash',
    'gemini-2.5-pro',
    'gemini-2.5-flash-lite',
    'gemini-2.0-flash',
  };

  static String normalizeGeminiModel(String value) {
    final String clean = value.trim();
    if (clean.isEmpty || retiredGeminiModels.contains(clean)) {
      return defaultGeminiModel;
    }
    return clean;
  }

  final String geminiKey;
  final String groqKey;
  final String geminiModel;
  final String groqModel;

  /// On by default. Both providers get the app's free keyless `web_search`
  /// tool. The toggle removes that tool and turns web answers off.
  final bool webSearch;

  /// `gemini`, `groq`, or empty for automatic routing (Gemini first).
  /// A preference is ignored when that provider has no key.
  final String preferredProvider;

  bool get hasGemini => geminiKey.trim().isNotEmpty;
  bool get hasGroq => groqKey.trim().isNotEmpty;
  bool get hasAny => hasGemini || hasGroq;

  String get geminiModelOrDefault => normalizeGeminiModel(geminiModel);

  String get groqModelOrDefault =>
      groqModel.trim().isEmpty ? defaultGroqModel : groqModel.trim();

  /// The chosen provider wins while its key exists. Without a choice, Gemini
  /// runs first whenever it has a key; otherwise Groq is the assistant. With
  /// no keys this still returns `gemini`, which the service reports as "add a
  /// key".
  String get primaryProvider {
    if (preferredProvider == 'groq' && hasGroq) return 'groq';
    if (preferredProvider == 'gemini' && hasGemini) return 'gemini';
    if (!hasAny) return 'gemini';
    return hasGemini ? 'gemini' : 'groq';
  }

  /// The other provider becomes the fallback when both keys exist. A single
  /// provider has no fallback (and must never ask for the missing one).
  String? get fallbackProvider {
    if (primaryProvider == 'gemini') return hasGroq ? 'groq' : null;
    return hasGemini ? 'gemini' : null;
  }

  /// Kept for callers that only need "which provider runs first".
  String get activeProvider => primaryProvider;

  AiConfig copyWith({
    String? geminiKey,
    String? groqKey,
    String? geminiModel,
    String? groqModel,
    bool? webSearch,
    String? preferredProvider,
  }) {
    return AiConfig(
      geminiKey: geminiKey ?? this.geminiKey,
      groqKey: groqKey ?? this.groqKey,
      geminiModel: geminiModel ?? this.geminiModel,
      groqModel: groqModel ?? this.groqModel,
      webSearch: webSearch ?? this.webSearch,
      preferredProvider: preferredProvider ?? this.preferredProvider,
    );
  }

  factory AiConfig.fromJson(Map<String, dynamic> json) {
    // The old xAI key must never be read as a Groq key. Only the new field is
    // accepted; a `grokKey` left in an old preferences file is ignored and is
    // removed by the next save.
    final String provider = jStr(json['preferredProvider']) == 'grok'
        ? 'groq'
        : jStr(json['preferredProvider']);
    return AiConfig(
      geminiKey: jStr(json['geminiKey']),
      groqKey: jStr(json['groqKey']),
      geminiModel: normalizeGeminiModel(
        jStr(json['geminiModel'], defaultGeminiModel),
      ),
      groqModel: jStr(json['groqModel'], defaultGroqModel),
      webSearch: jBool(json['webSearch'], true),
      preferredProvider: provider,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'geminiKey': geminiKey,
    'groqKey': groqKey,
    'geminiModel': geminiModel,
    'groqModel': groqModel,
    'webSearch': webSearch,
    'preferredProvider': preferredProvider,
  };
}
