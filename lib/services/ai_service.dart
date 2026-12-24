// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../ai/ai_tools.dart';
import '../models/ai_config.dart';
import '../models/custom_food.dart';
import '../models/food_entry.dart';
import '../models/json_helpers.dart';
import '../models/recipe.dart';

class AiException implements Exception {
  const AiException(this.message, {this.status});

  final String message;

  /// HTTP status when the provider answered; null for local failures.
  final int? status;

  @override
  String toString() => message;
}

/// One model id from a provider. Groq's `/models` answer has no free/paid
/// field, so [free] marks the ids that Groq documents on its free tier.
class GroqModelInfo {
  const GroqModelInfo(this.id, {this.free = false});

  final String id;
  final bool free;
}

class GroqModelCatalog {
  const GroqModelCatalog({
    required this.models,
    this.error = '',
    this.fromKey = false,
  });

  final List<GroqModelInfo> models;

  /// Empty when the live list was read. A short reason when the app fell back
  /// to its built-in list.
  final String error;

  /// True only when the ids came from the user's `/models` answer.
  final bool fromKey;

  bool get isEmpty => models.isEmpty;
}

/// One tool call the model asked for. [id] matches the provider's call id;
/// Gemini may omit it, so the agent assigns one before executing.
class AiToolCall {
  const AiToolCall({
    required this.id,
    required this.name,
    required this.args,
    this.signature = '',
  });

  final String id;
  final String name;
  final Map<String, dynamic> args;

  /// Gemini 3 `thoughtSignature`. It belongs to the model's function-call
  /// part and must go back unchanged, or the next tool round is a 400.
  final String signature;

  AiToolCall copyWith({String? id}) => AiToolCall(
    id: id ?? this.id,
    name: name,
    args: args,
    signature: signature,
  );
}

/// One provider-neutral turn in a live exchange. The same list is rendered for
/// Gemini and for Groq.
class AiProviderTurn {
  const AiProviderTurn.user(this.text)
    : role = 'user',
      calls = const <AiToolCall>[],
      toolCallId = '',
      toolName = '',
      result = null;

  const AiProviderTurn.assistant(this.text, this.calls)
    : role = 'assistant',
      toolCallId = '',
      toolName = '',
      result = null;

  const AiProviderTurn.tool({
    required this.toolCallId,
    required this.toolName,
    required this.result,
  }) : role = 'tool',
       text = '',
       calls = const <AiToolCall>[];

  final String role;
  final String text;
  final List<AiToolCall> calls;
  final String toolCallId;
  final String toolName;
  final Map<String, dynamic>? result;
}

class AiProviderReply {
  const AiProviderReply({
    required this.text,
    required this.calls,
    required this.provider,
    this.firstTokenMs = 0,
  });

  final String text;
  final List<AiToolCall> calls;

  /// `gemini` or `groq`.
  final String provider;

  /// Time from the request to the first visible text chunk. Zero when the
  /// provider answered in one piece.
  final int firstTokenMs;
}

/// The single call the chat agent needs. Injectable for tests and for a fake
/// provider in a widget test.
abstract class AiChatClient {
  Future<AiProviderReply> chatRound({
    required AiConfig config,
    required String system,
    required List<AiProviderTurn> turns,
    List<AiToolSpec>? tools,
    void Function(String chunk)? onText,
  });
}

/// Talks to the two supported providers:
/// - Google AI Studio / Gemini (`x-goog-api-key`)
/// - GroqCloud (OpenAI-compatible chat completions, bearer auth)
///
/// Keys and model ids come from [AiConfig] (Settings → AI); the app ships no
/// AI credentials of its own.
class AiService implements AiChatClient {
  AiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const String geminiBase =
      'https://generativelanguage.googleapis.com/v1beta';
  static const String groqBase = 'https://api.groq.com/openai/v1';
  static const Duration _timeout = Duration(seconds: 45);
  static const Duration _modelsTimeout = Duration(seconds: 12);

  /// Model lists are cheap but not free; one fetch per key per launch is
  /// enough. The key is only a map key in memory and is never logged.
  static final Map<String, GroqModelCatalog> _modelCache =
      <String, GroqModelCatalog>{};

  /// Groq documents these ids with free-tier access. The live `/models`
  /// answer is still the source of truth for availability.
  static const Set<String> knownFreeGroqModels = <String>{
    'openai/gpt-oss-120b',
    'openai/gpt-oss-20b',
    'qwen/qwen3.8-27b',
  };

  static void clearModelCache() => _modelCache.clear();

  /// Reads the models this key can use. If Groq cannot be reached, returns the
  /// built-in list with [GroqModelCatalog.error] set, so the picker still
  /// works and says why it is a fallback.
  Future<GroqModelCatalog> groqModels(String key) async {
    final String clean = key.trim();
    if (clean.isEmpty) {
      return const GroqModelCatalog(
        models: <GroqModelInfo>[],
        error: 'Enter a Groq key first.',
      );
    }
    final GroqModelCatalog? cached = _modelCache[clean];
    if (cached != null) return cached;
    try {
      final http.Response response = await _client
          .get(
            Uri.parse('$groqBase/models'),
            headers: <String, String>{
              'Authorization': 'Bearer $clean',
              'Content-Type': 'application/json',
            },
          )
          .timeout(_modelsTimeout);
      if (response.statusCode != 200) {
        return _fallbackCatalog(_errorFor(response, 'groq').message);
      }
      final Map<String, dynamic> data = jMap(jsonDecode(response.body));
      final List<String> ids = <String>[];
      for (final Map<String, dynamic> model in jMapList(data['data'])) {
        if (!jBool(model['active'], true)) continue;
        final String id = jStr(model['id']).trim();
        if (id.isEmpty || !_isChatModel(id)) continue;
        if (!ids.contains(id)) ids.add(id);
      }
      if (ids.isEmpty) {
        return _fallbackCatalog('Groq returned no chat models for this key.');
      }
      ids.sort();
      if (ids.remove(AiConfig.defaultGroqModel)) {
        ids.insert(0, AiConfig.defaultGroqModel);
      }
      final GroqModelCatalog catalog = GroqModelCatalog(
        models: <GroqModelInfo>[
          for (final String id in ids)
            GroqModelInfo(id, free: knownFreeGroqModels.contains(id)),
        ],
        fromKey: true,
      );
      _modelCache[clean] = catalog;
      return catalog;
    } on TimeoutException {
      return _fallbackCatalog('Groq took too long to list its models.');
    } catch (_) {
      return _fallbackCatalog('Could not reach Groq to list its models.');
    }
  }

  static bool _isChatModel(String id) {
    final String lower = id.toLowerCase();
    for (final String notChat in <String>[
      'whisper',
      'tts',
      'guard',
      'safeguard',
      'orpheus',
      'embedding',
      'embed',
    ]) {
      if (lower.contains(notChat)) return false;
    }
    return true;
  }

  static GroqModelCatalog _fallbackCatalog(String error) => GroqModelCatalog(
    models: <GroqModelInfo>[
      for (final String id in AiConfig.fallbackGroqModels)
        GroqModelInfo(id, free: knownFreeGroqModels.contains(id)),
    ],
    error: error,
  );

  Future<List<FoodDraft>> parseMeal({
    required String input,
    required AiConfig config,
    required List<CustomFood> customFoods,
    required List<Recipe> recipes,
  }) async {
    if (!config.hasAny) {
      throw const AiException(
        'Add your Google AI Studio or Groq key in Settings → AI first.',
      );
    }
    final String prompt = buildMealPrompt(input, customFoods, recipes);

    // Gemini is primary when it has a key; Groq is retried automatically on
    // any Gemini failure (bad key, rate limit, network, unreadable answer).
    // A Groq-only setup runs Groq directly and never touches Gemini.
    final List<String> providers = <String>[
      config.primaryProvider,
      if (config.fallbackProvider != null) config.fallbackProvider!,
    ];
    final List<String> failures = <String>[];
    for (final String provider in providers) {
      try {
        final String text = provider == 'groq'
            ? await _groqChat(config, prompt)
            : await _geminiGenerate(config, <Map<String, dynamic>>[
                <String, dynamic>{'text': prompt},
              ]);
        return parseEntries(text);
      } on AiException catch (error) {
        failures.add(error.message);
      }
    }

    if (failures.length == 1) throw AiException(failures.single);
    throw AiException(
      'Gemini failed: ${failures[0]} Groq fallback also failed: ${failures[1]}',
    );
  }

  // ---------------------------------------------------------------------------
  // Chat with tools
  // ---------------------------------------------------------------------------

  @override
  Future<AiProviderReply> chatRound({
    required AiConfig config,
    required String system,
    required List<AiProviderTurn> turns,
    List<AiToolSpec>? tools,
    void Function(String chunk)? onText,
  }) async {
    final List<AiToolSpec> selected = tools ?? kAiTools;
    if (!config.hasAny) {
      throw const AiException(
        'Add your Google AI Studio or Groq key in Settings → AI first.',
      );
    }
    final List<String> providers = <String>[
      config.primaryProvider,
      if (config.fallbackProvider != null) config.fallbackProvider!,
    ];
    final List<String> failures = <String>[];
    AiException? lastFailure;
    for (final String provider in providers) {
      try {
        // An empty chunk clears a partial stream before a fallback provider.
        onText?.call('');
        return await _round(
          provider,
          config,
          system,
          turns,
          selected,
          onText: onText,
        );
      } on TimeoutException {
        lastFailure = AiException('$provider timed out.');
        failures.add(lastFailure.message);
      } on AiException catch (error) {
        lastFailure = error;
        failures.add(error.message);
      } catch (_) {
        lastFailure = AiException('$provider could not be reached.');
        failures.add(lastFailure.message);
      }
    }
    // Keep the provider's status code for the single-provider case. The chat
    // uses it to show the right rate-limit explanation.
    if (failures.length == 1 && lastFailure != null) throw lastFailure;
    throw AiException(
      'Gemini failed: ${failures[0]} Groq fallback also failed: ${failures[1]}',
    );
  }

  /// Runs one round. Gemini uses the app's own keyless `web_search` tool; it
  /// does not add Google's native grounding on top. Sending both a native
  /// search tool and twenty function declarations caused avoidable 400s and a
  /// second request on every rate-limit error. A 429 is never retried here:
  /// that doubled the quota use and made the free tier run out faster.
  Future<AiProviderReply> _round(
    String provider,
    AiConfig config,
    String system,
    List<AiProviderTurn> turns,
    List<AiToolSpec> tools, {
    void Function(String chunk)? onText,
  }) async {
    if (provider == 'groq') {
      return _groqRound(config, system, turns, tools, onText: onText);
    }
    return _geminiRound(config, system, turns, tools, onText: onText);
  }

  Future<AiProviderReply> _geminiRound(
    AiConfig config,
    String system,
    List<AiProviderTurn> turns,
    List<AiToolSpec> tools, {
    void Function(String chunk)? onText,
  }) async {
    if (!config.hasGemini) {
      throw const AiException(
        'Add your Google AI Studio key in Settings → AI.',
      );
    }
    final List<Map<String, dynamic>> contents = <Map<String, dynamic>>[];
    for (final AiProviderTurn turn in turns) {
      if (turn.role == 'tool') {
        final Map<String, dynamic> part = <String, dynamic>{
          'functionResponse': <String, dynamic>{
            'name': turn.toolName,
            if (turn.toolCallId.isNotEmpty) 'id': turn.toolCallId,
            'response': <String, dynamic>{
              'result': turn.result ?? const <String, dynamic>{},
            },
          },
        };
        // All answers to one model turn belong in one user content.
        final Map<String, dynamic>? last = contents.isEmpty
            ? null
            : contents.last;
        final List<Object?> lastParts = last == null
            ? const <Object?>[]
            : (last['parts'] as List<Object?>? ?? const <Object?>[]);
        final bool lastIsTool =
            last != null &&
            last['role'] == 'user' &&
            lastParts.any(
              (Object? p) => p is Map && p.containsKey('functionResponse'),
            );
        if (lastIsTool) {
          lastParts.add(part);
        } else {
          contents.add(<String, dynamic>{
            'role': 'user',
            'parts': <Object?>[part],
          });
        }
        continue;
      }
      if (turn.role == 'assistant') {
        final List<Map<String, dynamic>> parts = <Map<String, dynamic>>[
          if (turn.text.trim().isNotEmpty)
            <String, dynamic>{'text': turn.text.trim()},
          for (final AiToolCall call in turn.calls)
            <String, dynamic>{
              'functionCall': <String, dynamic>{
                'name': call.name,
                if (call.id.isNotEmpty) 'id': call.id,
                'args': call.args,
              },
              // Gemini 3 requires the signature on the same part, unchanged.
              if (call.signature.isNotEmpty) 'thoughtSignature': call.signature,
            },
        ];
        if (parts.isEmpty) continue;
        contents.add(<String, dynamic>{'role': 'model', 'parts': parts});
        continue;
      }
      contents.add(<String, dynamic>{
        'role': 'user',
        'parts': <Map<String, dynamic>>[
          <String, dynamic>{'text': turn.text},
        ],
      });
    }

    final Map<String, dynamic> body = <String, dynamic>{
      'systemInstruction': <String, dynamic>{
        'parts': <Map<String, dynamic>>[
          <String, dynamic>{'text': system},
        ],
      },
      'contents': contents,
      'tools': <Map<String, dynamic>>[
        <String, dynamic>{
          'functionDeclarations': tools
              .map((AiToolSpec tool) => tool.toGemini())
              .toList(growable: false),
        },
      ],
      'generationConfig': <String, dynamic>{
        'temperature': 0.35,
        // Short nutrition answers do not need a long output budget. A cap
        // also keeps a slow model from streaming for a minute. Do not force
        // a thinking level: Flash-Lite already defaults to `minimal`, and
        // newer Flash models reject `minimal` with a 400.
        'maxOutputTokens': 1024,
      },
    };

    if (onText != null) {
      return _geminiStream(config, body, onText);
    }
    final http.Response response = await _client
        .post(
          Uri.parse(
            '$geminiBase/models/${config.geminiModelOrDefault}:generateContent',
          ),
          headers: <String, String>{
            'Content-Type': 'application/json',
            'x-goog-api-key': config.geminiKey.trim(),
          },
          body: jsonEncode(body),
        )
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw _errorFor(response, 'gemini');
    }

    final Map<String, dynamic> data = jMap(jsonDecode(response.body));
    final Object? candidates = data['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      final String blocked = jStr(jMap(data['promptFeedback'])['blockReason']);
      throw AiException(
        blocked.isEmpty
            ? 'Gemini returned no answer.'
            : 'Gemini blocked that request ($blocked).',
      );
    }
    final Map<String, dynamic> content = jMap(
      jMap(candidates.first)['content'],
    );
    final StringBuffer text = StringBuffer();
    final List<AiToolCall> calls = <AiToolCall>[];
    for (final Map<String, dynamic> part in jMapList(content['parts'])) {
      final String chunk = jStr(part['text']);
      if (chunk.isNotEmpty) text.write(chunk);
      final Map<String, dynamic> call = jMap(part['functionCall']);
      if (call.isNotEmpty) {
        // Gemini 3 puts the signature on the part; 2.5 put it inside the call.
        final String signature = jStr(part['thoughtSignature']).isNotEmpty
            ? jStr(part['thoughtSignature'])
            : jStr(call['thoughtSignature']);
        calls.add(
          AiToolCall(
            id: jStr(call['id']),
            name: jStr(call['name']),
            args: jMap(call['args']),
            signature: signature,
          ),
        );
      }
    }
    if (text.toString().trim().isEmpty && calls.isEmpty) {
      throw const AiException('Gemini returned an empty answer.');
    }
    return AiProviderReply(
      text: text.toString().trim(),
      calls: calls,
      provider: 'gemini',
    );
  }

  Future<AiProviderReply> _groqRound(
    AiConfig config,
    String system,
    List<AiProviderTurn> turns,
    List<AiToolSpec> tools, {
    void Function(String chunk)? onText,
  }) async {
    if (!config.hasGroq) {
      throw const AiException('Add your Groq key in Settings → AI.');
    }
    final List<Map<String, dynamic>> messages = <Map<String, dynamic>>[
      <String, dynamic>{'role': 'system', 'content': system},
    ];
    for (final AiProviderTurn turn in turns) {
      if (turn.role == 'tool') {
        messages.add(<String, dynamic>{
          'role': 'tool',
          'tool_call_id': turn.toolCallId,
          'content': jsonEncode(turn.result ?? const <String, dynamic>{}),
        });
        continue;
      }
      if (turn.role == 'assistant') {
        messages.add(<String, dynamic>{
          'role': 'assistant',
          'content': turn.text.trim().isEmpty ? null : turn.text.trim(),
          if (turn.calls.isNotEmpty)
            'tool_calls': <Map<String, dynamic>>[
              for (final AiToolCall call in turn.calls)
                <String, dynamic>{
                  'id': call.id,
                  'type': 'function',
                  'function': <String, dynamic>{
                    'name': call.name,
                    'arguments': jsonEncode(call.args),
                  },
                },
            ],
        });
        continue;
      }
      messages.add(<String, dynamic>{'role': 'user', 'content': turn.text});
    }

    final Map<String, dynamic> body = <String, dynamic>{
      'model': config.groqModelOrDefault,
      'messages': messages,
      // Groq has no Live Search. Only the app's own functions are sent.
      'tools': <Map<String, dynamic>>[
        ...tools.map((AiToolSpec tool) => tool.toOpenAi(compact: true)),
      ],
      'tool_choice': 'auto',
      'temperature': 0.35,
      // Groq's free tier counts input and output together against a per-minute
      // token cap. Keep answers short so one tool round does not consume it.
      'max_tokens': 800,
    };
    if (onText != null) {
      return _groqStream(config, body, onText);
    }
    final http.Response response = await _client
        .post(
          Uri.parse('$groqBase/chat/completions'),
          headers: _groqHeaders(config),
          body: jsonEncode(body),
        )
        .timeout(_timeout);
    if (response.statusCode != 200) throw _errorFor(response, 'groq');

    final Map<String, dynamic> data = jMap(jsonDecode(response.body));
    final Object? choices = data['choices'];
    if (choices is! List || choices.isEmpty) {
      throw const AiException('Groq returned no answer.');
    }
    final Map<String, dynamic> message = jMap(jMap(choices.first)['message']);
    final String text = jStr(message['content']).trim();
    final List<AiToolCall> calls = <AiToolCall>[];
    final Object? rawCalls = message['tool_calls'];
    if (rawCalls is List) {
      for (final Object? raw in rawCalls) {
        final Map<String, dynamic> entry = jMap(raw);
        final Map<String, dynamic> function = jMap(entry['function']);
        final Object? rawArgs = function['arguments'];
        Map<String, dynamic> args = <String, dynamic>{};
        if (rawArgs is Map) {
          args = jMap(rawArgs);
        } else if (rawArgs is String && rawArgs.trim().isNotEmpty) {
          try {
            args = jMap(jsonDecode(rawArgs));
          } on FormatException {
            throw const AiException('Groq sent unreadable tool arguments.');
          }
        }
        calls.add(
          AiToolCall(
            id: jStr(entry['id']),
            name: jStr(function['name']),
            args: args,
          ),
        );
      }
    }
    if (text.isEmpty && calls.isEmpty) {
      throw const AiException('Groq returned an empty answer.');
    }
    return AiProviderReply(text: text, calls: calls, provider: 'groq');
  }

  /// Gemini's SSE stream. Text is handed to [onText] as it arrives; the final
  /// reply still contains the full text and every function call, so the tool
  /// loop does not change.
  Future<AiProviderReply> _geminiStream(
    AiConfig config,
    Map<String, dynamic> body,
    void Function(String chunk) onText,
  ) async {
    final Stopwatch watch = Stopwatch()..start();
    final http.Request request =
        http.Request(
            'POST',
            Uri.parse(
              '$geminiBase/models/${config.geminiModelOrDefault}:streamGenerateContent?alt=sse',
            ),
          )
          ..headers.addAll(<String, String>{
            'Content-Type': 'application/json',
            'x-goog-api-key': config.geminiKey.trim(),
          })
          ..body = jsonEncode(body);
    final http.StreamedResponse response = await _client
        .send(request)
        .timeout(_timeout);
    if (response.statusCode != 200) {
      final String error = await response.stream.bytesToString();
      throw _errorFor(
        http.Response(error, response.statusCode, headers: response.headers),
        'gemini',
      );
    }

    final StringBuffer text = StringBuffer();
    final List<AiToolCall> calls = <AiToolCall>[];
    int firstTokenMs = 0;
    String blocked = '';
    final Stream<String> lines = response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .timeout(_timeout);
    await for (final String line in lines) {
      final String trimmed = line.trim();
      if (!trimmed.startsWith('data:')) continue;
      final String payload = trimmed.substring(5).trim();
      if (payload.isEmpty || payload == '[DONE]') continue;
      final Map<String, dynamic> data;
      try {
        data = jMap(jsonDecode(payload));
      } on FormatException {
        continue;
      }
      final Object? providerError = data['error'];
      if (providerError is Map) {
        throw AiException(
          jStr(jMap(providerError)['message'], 'Gemini stream failed.'),
        );
      }
      final Object? candidates = data['candidates'];
      if (candidates is! List || candidates.isEmpty) {
        blocked = jStr(jMap(data['promptFeedback'])['blockReason']);
        continue;
      }
      final Map<String, dynamic> content = jMap(
        jMap(candidates.first)['content'],
      );
      for (final Map<String, dynamic> part in jMapList(content['parts'])) {
        final String chunk = jStr(part['text']);
        if (chunk.isNotEmpty) {
          if (firstTokenMs == 0) firstTokenMs = watch.elapsedMilliseconds;
          text.write(chunk);
          onText(chunk);
        }
        final Map<String, dynamic> call = jMap(part['functionCall']);
        if (call.isNotEmpty) {
          final String signature = jStr(part['thoughtSignature']).isNotEmpty
              ? jStr(part['thoughtSignature'])
              : jStr(call['thoughtSignature']);
          calls.add(
            AiToolCall(
              id: jStr(call['id']),
              name: jStr(call['name']),
              args: jMap(call['args']),
              signature: signature,
            ),
          );
        }
      }
    }
    if (text.toString().trim().isEmpty && calls.isEmpty) {
      throw AiException(
        blocked.isEmpty
            ? 'Gemini returned an empty answer.'
            : 'Gemini blocked that request ($blocked).',
      );
    }
    return AiProviderReply(
      text: text.toString().trim(),
      calls: calls,
      provider: 'gemini',
      firstTokenMs: firstTokenMs,
    );
  }

  /// Groq follows the OpenAI streaming format. Tool-call fragments arrive in
  /// pieces, so id, name and JSON arguments are joined by their index first.
  Future<AiProviderReply> _groqStream(
    AiConfig config,
    Map<String, dynamic> body,
    void Function(String chunk) onText,
  ) async {
    final Stopwatch watch = Stopwatch()..start();
    final http.Request request =
        http.Request('POST', Uri.parse('$groqBase/chat/completions'))
          ..headers.addAll(_groqHeaders(config))
          ..body = jsonEncode(<String, dynamic>{...body, 'stream': true});
    final http.StreamedResponse response = await _client
        .send(request)
        .timeout(_timeout);
    if (response.statusCode != 200) {
      final String error = await response.stream.bytesToString();
      throw _errorFor(
        http.Response(error, response.statusCode, headers: response.headers),
        'groq',
      );
    }

    final StringBuffer text = StringBuffer();
    final Map<int, Map<String, String>> fragments =
        <int, Map<String, String>>{};
    int firstTokenMs = 0;
    final Stream<String> lines = response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .timeout(_timeout);
    await for (final String line in lines) {
      final String trimmed = line.trim();
      if (!trimmed.startsWith('data:')) continue;
      final String payload = trimmed.substring(5).trim();
      if (payload.isEmpty || payload == '[DONE]') continue;
      final Map<String, dynamic> data;
      try {
        data = jMap(jsonDecode(payload));
      } on FormatException {
        continue;
      }
      final Object? providerError = data['error'];
      if (providerError is Map) {
        throw AiException(
          jStr(jMap(providerError)['message'], 'Groq stream failed.'),
        );
      }
      final Object? choices = data['choices'];
      if (choices is! List || choices.isEmpty) continue;
      final Map<String, dynamic> delta = jMap(jMap(choices.first)['delta']);
      final String chunk = jStr(delta['content']);
      if (chunk.isNotEmpty) {
        if (firstTokenMs == 0) firstTokenMs = watch.elapsedMilliseconds;
        text.write(chunk);
        onText(chunk);
      }
      final Object? rawCalls = delta['tool_calls'];
      if (rawCalls is! List) continue;
      for (final Object? raw in rawCalls) {
        final Map<String, dynamic> entry = jMap(raw);
        final int index = jInt(entry['index']);
        final Map<String, String> slot = fragments.putIfAbsent(
          index,
          () => <String, String>{'id': '', 'name': '', 'args': ''},
        );
        slot['id'] = slot['id']! + jStr(entry['id']);
        final Map<String, dynamic> function = jMap(entry['function']);
        slot['name'] = slot['name']! + jStr(function['name']);
        slot['args'] = slot['args']! + jStr(function['arguments']);
      }
    }

    final List<int> indexes = fragments.keys.toList(growable: false)..sort();
    final List<AiToolCall> calls = <AiToolCall>[];
    for (final int index in indexes) {
      final Map<String, String> slot = fragments[index]!;
      final String rawArgs = slot['args']!.trim();
      Map<String, dynamic> args = <String, dynamic>{};
      if (rawArgs.isNotEmpty) {
        try {
          args = jMap(jsonDecode(rawArgs));
        } on FormatException {
          throw const AiException('Groq sent unreadable tool arguments.');
        }
      }
      calls.add(AiToolCall(id: slot['id']!, name: slot['name']!, args: args));
    }
    if (text.toString().trim().isEmpty && calls.isEmpty) {
      throw const AiException('Groq returned an empty answer.');
    }
    return AiProviderReply(
      text: text.toString().trim(),
      calls: calls,
      provider: 'groq',
      firstTokenMs: firstTokenMs,
    );
  }

  /// One-token round trip so the Settings button proves the key *and* model
  /// rather than only checking that a string exists.
  Future<String> testConnection(AiConfig config, String provider) async {
    if (provider == 'groq') {
      if (!config.hasGroq) {
        throw const AiException('Enter your Groq key first.');
      }
      final String model = config.groqModelOrDefault;
      final http.Response response = await _client
          .post(
            Uri.parse('$groqBase/chat/completions'),
            headers: _groqHeaders(config),
            body: jsonEncode(<String, dynamic>{
              'model': model,
              'messages': <Map<String, dynamic>>[
                <String, dynamic>{'role': 'user', 'content': 'Reply with OK.'},
              ],
              'max_tokens': 1,
            }),
          )
          .timeout(_timeout);
      if (response.statusCode != 200) throw _errorFor(response, 'groq');
      return 'Groq OK · $model';
    }

    if (!config.hasGemini) {
      throw const AiException('Enter your Google AI Studio key first.');
    }
    final String model = config.geminiModelOrDefault;
    final http.Response response = await _client
        .post(
          Uri.parse('$geminiBase/models/$model:generateContent'),
          headers: <String, String>{
            'Content-Type': 'application/json',
            'x-goog-api-key': config.geminiKey.trim(),
          },
          body: jsonEncode(<String, dynamic>{
            'contents': <Map<String, dynamic>>[
              <String, dynamic>{
                'role': 'user',
                'parts': <Map<String, dynamic>>[
                  <String, dynamic>{'text': 'Reply with OK.'},
                ],
              },
            ],
            'generationConfig': <String, dynamic>{'maxOutputTokens': 16},
          }),
        )
        .timeout(_timeout);
    if (response.statusCode != 200) throw _errorFor(response, 'gemini');
    return 'Gemini OK · $model';
  }

  Future<String> _geminiGenerate(
    AiConfig config,
    List<Map<String, dynamic>> parts,
  ) async {
    if (!config.hasGemini) {
      throw const AiException(
        'Add your Google AI Studio key in Settings → AI.',
      );
    }
    final http.Response response = await _client
        .post(
          Uri.parse(
            '$geminiBase/models/${config.geminiModelOrDefault}:generateContent',
          ),
          headers: <String, String>{
            'Content-Type': 'application/json',
            'x-goog-api-key': config.geminiKey.trim(),
          },
          body: jsonEncode(<String, dynamic>{
            'contents': <Map<String, dynamic>>[
              <String, dynamic>{'role': 'user', 'parts': parts},
            ],
          }),
        )
        .timeout(_timeout);
    if (response.statusCode != 200) throw _errorFor(response, 'gemini');
    return textFromResponse(jsonDecode(response.body));
  }

  Future<String> _groqChat(AiConfig config, String prompt) async {
    if (!config.hasGroq) {
      throw const AiException('Add your Groq key in Settings → AI.');
    }
    final http.Response response = await _client
        .post(
          Uri.parse('$groqBase/chat/completions'),
          headers: _groqHeaders(config),
          body: jsonEncode(<String, dynamic>{
            'model': config.groqModelOrDefault,
            'messages': <Map<String, dynamic>>[
              <String, dynamic>{'role': 'user', 'content': prompt},
            ],
            'temperature': 0.2,
          }),
        )
        .timeout(_timeout);
    if (response.statusCode != 200) throw _errorFor(response, 'groq');

    final Map<String, dynamic> data = jMap(jsonDecode(response.body));
    final Object? choices = data['choices'];
    if (choices is! List || choices.isEmpty) {
      throw const AiException('Groq returned no answer.');
    }
    final String content = jStr(
      jMap(jMap(choices.first)['message'])['content'],
    );
    if (content.trim().isEmpty) {
      throw const AiException('Groq returned an empty answer.');
    }
    return content;
  }

  Map<String, String> _groqHeaders(AiConfig config) => <String, String>{
    'Content-Type': 'application/json',
    'Authorization': 'Bearer ${config.groqKey.trim()}',
  };

  static AiException _errorFor(http.Response response, String provider) {
    final String label = provider == 'groq' ? 'Groq' : 'Google AI Studio';
    final int status = response.statusCode;
    final String detail = _providerDetail(response.body);
    final String suffix = detail.isEmpty ? '' : ' $detail';
    if (status == 400) {
      return AiException(
        '$label rejected the request (400). A model or tool option may not be supported.$suffix',
        status: status,
      );
    }
    if (status == 401 || status == 403) {
      return AiException(
        '$label rejected that key ($status). Check it in Settings → AI.$suffix',
        status: status,
      );
    }
    if (status == 404) {
      return AiException(
        '$label could not find ${provider == 'gemini' ? 'the model' : 'that model'}. Check the model name in Settings → AI.$suffix',
        status: status,
      );
    }
    if (status == 429) {
      final String retry = response.headers['retry-after'] ?? '';
      final String wait = retry.isEmpty
          ? 'Wait about a minute'
          : 'Wait ${retry}s';
      final String limit = provider == 'groq'
          ? 'Groq free tier allows about 8,000 tokens per minute.'
          : 'The Gemini free tier has a per-minute and daily limit.';
      return AiException(
        '$label free limit reached (429). $limit $wait, or switch provider in Settings → AI.$suffix',
        status: status,
      );
    }
    return AiException(
      '$label request failed ($status).$suffix',
      status: status,
    );
  }

  /// Provider error bodies contain the useful reason (bad model, missing
  /// permission, quota). Keep one short line; never log the request or key.
  static String _providerDetail(String body) {
    if (body.trim().isEmpty) return '';
    try {
      final Map<String, dynamic> map = jMap(jsonDecode(body));
      final Object? error = map['error'];
      final String message = error is Map
          ? jStr(jMap(error)['message'])
          : error is String
          ? error
          : jStr(map['message']);
      final String clean = message.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (clean.isEmpty) return '';
      return clean.length > 220 ? '${clean.substring(0, 220)}…' : clean;
    } catch (_) {
      return '';
    }
  }

  static String textFromResponse(Object? payload) {
    final Map<String, dynamic> data = jMap(payload);
    final Object? candidates = data['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      throw const AiException('The AI returned no answer.');
    }
    final Map<String, dynamic> content = jMap(
      jMap(candidates.first)['content'],
    );
    final Object? parts = content['parts'];
    if (parts is! List) return '';
    final StringBuffer buffer = StringBuffer();
    for (final Object? part in parts) {
      buffer.write(jStr(jMap(part)['text']));
    }
    return buffer.toString();
  }

  /// Pulls the JSON array out of the model answer, tolerating code fences and
  /// surrounding prose — the same `indexOf('[') … lastIndexOf(']')` strategy as
  /// the web app, with real error reporting.
  static List<FoodDraft> parseEntries(String text) {
    final int start = text.indexOf('[');
    final int end = text.lastIndexOf(']');
    if (start < 0 || end <= start) {
      throw const AiException('Invalid response format from AI.');
    }
    Object? decoded;
    try {
      decoded = jsonDecode(text.substring(start, end + 1));
    } on FormatException {
      throw const AiException('The AI answer could not be read.');
    }
    if (decoded is! List || decoded.isEmpty) {
      throw const AiException('No foods were found in that description.');
    }
    return decoded
        .map((Object? entry) => FoodDraft.fromJson(jMap(entry)))
        .where((FoodDraft draft) => draft.name.trim().isNotEmpty)
        .toList(growable: false);
  }

  /// Verbatim port of the prompt (and its custom-food/recipe context).
  static String buildMealPrompt(
    String input,
    List<CustomFood> customFoods,
    List<Recipe> recipes,
  ) {
    final String foods = jsonEncode(
      customFoods
          .map(
            (CustomFood f) => <String, dynamic>{
              'name': f.name,
              'calories': f.calories,
              'protein': f.protein,
              'carbs': f.carbs,
              'fats': f.fats,
              'sodium': f.sodium,
              'servingSizeGrams': f.servingSizeGrams,
              'servingUnitName': f.servingUnitName,
            },
          )
          .toList(growable: false),
    );
    final String recipeContext = jsonEncode(
      recipes
          .map(
            (Recipe r) => <String, dynamic>{
              'name': r.name,
              'ingredients': r.ingredients
                  .map((RecipeIngredient i) => i.toJson())
                  .toList(growable: false),
            },
          )
          .toList(growable: false),
    );

    return '''You are a nutrition log assistant for an app called GymFi. 
The user says: "$input"

Context:
1. Custom Foods in User's Database: $foods
2. Custom Recipes in User's Box: $recipeContext

Goal: Parse the user's input and find which foods or recipes they ate. 
- If the food matches a item in "Custom Foods" (case-insensitive or close match), use those nutrition values.
- If it matches a "Recipe", treat it as a single entry with the sum of its ingredients' nutrition.
- If it doesn't match either, use your internal nutrition knowledge for a standard portion.
- Estimate amounts if the user didn't specify (e.g. "an egg" = 1 egg / 50g).

Return a JSON array of objects with this schema:
{
  "name": string,
  "amount": number,
  "amountType": string,
  "calories": number,
  "protein": number,
  "carbs": number,
  "fats": number,
  "sodium": number
}

Only return the array. No markdown, no chat.''';
  }
}
