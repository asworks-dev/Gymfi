// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';

import '../models/ai_chat.dart';
import '../models/ai_config.dart';
import '../services/ai_service.dart';
import 'ai_tools.dart';
import 'ai_toolbox.dart';
import 'tool_router.dart';

/// One tool call and how long the app took to run it. This is local tool time,
/// not the provider's time.
class AiToolCallTrace {
  const AiToolCallTrace({required this.name, required this.ms});

  final String name;
  final int ms;

  Map<String, dynamic> toJson() => <String, dynamic>{'name': name, 'ms': ms};
}

/// One measured request. [firstReplyMs] is the time to the first visible text
/// chunk when the provider streams, otherwise the first complete reply. The
/// numbers are used by the trace and tests; they are not shown in the chat.
class AiRequestTrace {
  const AiRequestTrace({
    required this.provider,
    required this.model,
    required this.tools,
    required this.toolCalls,
    required this.toolCount,
    required this.toolSchemaChars,
    required this.promptChars,
    required this.historyMessages,
    required this.rounds,
    required this.firstReplyMs,
    required this.totalMs,
  });

  final String provider;
  final String model;
  final List<String> tools;
  final List<AiToolCallTrace> toolCalls;
  final int toolCount;
  final int toolSchemaChars;
  final int promptChars;
  final int historyMessages;
  final int rounds;
  final int firstReplyMs;
  final int totalMs;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'provider': provider,
    'model': model,
    'tools': tools,
    'tool_calls': <Map<String, dynamic>>[
      for (final AiToolCallTrace call in toolCalls) call.toJson(),
    ],
    'tool_count': toolCount,
    'tool_schema_chars': toolSchemaChars,
    'prompt_chars': promptChars,
    'history_messages': historyMessages,
    'rounds': rounds,
    'first_reply_ms': firstReplyMs,
    'total_ms': totalMs,
  };
}

/// The answer to one user message: the text to show, the last artifact a tool
/// produced, and the measured request trace.
class AiExchange {
  const AiExchange({required this.text, this.artifact, required this.trace});

  final String text;
  final AiArtifact? artifact;
  final AiRequestTrace trace;
}

/// Runs the tool loop: ask the model, run the tools it asks for, send the
/// results back, repeat until it answers in words. Three rounds is enough for
/// search → read → write without letting a confused model loop forever.
class AiAgent {
  AiAgent({
    required this.client,
    required this.toolbox,
    required this.config,
    required this.system,
  });

  static const int maxRounds = 3;

  /// Groq's free tier allows about 8,000 tokens per minute. A third request
  /// with the full tool list can cross that line, so Groq gets two rounds:
  /// call the tools (in parallel when possible), then answer.
  static const int maxGroqRounds = 2;
  static const int maxHistoryMessages = 6;

  /// A hard character budget for old chat turns. Long saved conversations
  /// otherwise ride along on every tool round and eat Groq's 8,000-token
  /// free-tier minute before the model can answer.
  static const int maxHistoryChars = 1200;

  /// Tool lists are capped so one large Vault or recipe list cannot turn the
  /// next provider request into a rate-limit error.
  static const int maxToolListItems = 20;
  static const int maxToolStringChars = 700;

  final AiChatClient client;
  final AiToolbox toolbox;
  final AiConfig config;
  final String system;

  Future<AiExchange> ask({
    required List<AiChatMessage> history,
    required String userText,
    void Function(String chunk)? onText,
  }) async {
    final Stopwatch watch = Stopwatch()..start();
    final List<AiToolSpec> tools = selectAiTools(
      userText,
      web: config.webSearch,
    );
    final List<String> toolNames = tools
        .map((AiToolSpec tool) => tool.name)
        .toList(growable: false);
    final List<AiToolCallTrace> callTrace = <AiToolCallTrace>[];
    final int schemaChars = jsonEncode(
      tools
          .map(
            (AiToolSpec tool) =>
                tool.toOpenAi(compact: config.primaryProvider == 'groq'),
          )
          .toList(growable: false),
    ).length;
    final List<AiChatMessage> recent = <AiChatMessage>[];
    int historyChars = 0;
    for (final AiChatMessage message in history.reversed) {
      if (recent.length >= maxHistoryMessages) break;
      final int length = message.text.length;
      if (recent.isNotEmpty && historyChars + length > maxHistoryChars) break;
      recent.insert(0, message);
      historyChars += length;
    }
    final List<AiProviderTurn> turns = <AiProviderTurn>[
      for (final AiChatMessage message in recent)
        message.isUser
            ? AiProviderTurn.user(message.text)
            : AiProviderTurn.assistant(message.text, const <AiToolCall>[]),
      AiProviderTurn.user(userText),
    ];

    // Once a provider answers, keep using it for the next tool round. Without
    // this, every round retried a failing primary (for example an expired
    // Gemini key) before falling back, which doubled requests and burned the
    // fallback provider's free quota.
    AiConfig active = config;
    String provider = active.primaryProvider;
    int roundCap = active.primaryProvider == 'groq' ? maxGroqRounds : maxRounds;
    int? firstReplyMs;
    int rounds = 0;
    AiArtifact? artifact;
    for (int round = 0; round < roundCap; round++) {
      final AiProviderReply reply = await client.chatRound(
        config: active,
        system: system,
        turns: turns,
        tools: tools,
        onText: onText,
      );
      rounds++;
      firstReplyMs ??= reply.firstTokenMs > 0
          ? reply.firstTokenMs
          : watch.elapsedMilliseconds;
      provider = reply.provider;
      if (active.primaryProvider != provider) {
        active = active.copyWith(preferredProvider: provider);
      }
      if (active.primaryProvider == 'groq') {
        roundCap = maxGroqRounds;
      }
      if (reply.calls.isEmpty) {
        final String text = reply.text.trim();
        if (text.isEmpty) {
          throw const AiException('The assistant returned an empty answer.');
        }
        return AiExchange(
          text: text,
          artifact: artifact,
          trace: _trace(
            provider: provider,
            toolNames: toolNames,
            callTrace: callTrace,
            schemaChars: schemaChars,
            historyCount: recent.length,
            rounds: rounds,
            firstReplyMs: firstReplyMs,
            watch: watch,
          ),
        );
      }

      // Groq's OpenAI-compatible tool result needs an id. Gemini may omit it,
      // and inventing one makes the matching functionResponse invalid. Keep
      // Gemini's id absent so the response is matched by name and order.
      final List<AiToolCall> calls = <AiToolCall>[
        for (int i = 0; i < reply.calls.length; i++)
          reply.calls[i].id.isEmpty && reply.provider == 'groq'
              ? reply.calls[i].copyWith(id: 'call_${round}_$i')
              : reply.calls[i],
      ];
      // Text beside a tool call was only a status line. Clear it before the
      // tools run, so the next round streams the real answer into a clean card.
      onText?.call('');
      turns.add(AiProviderTurn.assistant(reply.text.trim(), calls));
      for (final AiToolCall call in calls) {
        final Stopwatch callWatch = Stopwatch()..start();
        final AiToolResult result = await toolbox.run(call.name, call.args);
        callWatch.stop();
        callTrace.add(
          AiToolCallTrace(name: call.name, ms: callWatch.elapsedMilliseconds),
        );
        if (result.artifact != null) artifact = result.artifact;
        turns.add(
          AiProviderTurn.tool(
            toolCallId: call.id,
            toolName: call.name,
            result: _boundedToolResult(result.data),
          ),
        );
      }
    }

    return AiExchange(
      text:
          'I used several tools but could not finish that request. '
          'Please ask again in a simpler way.',
      artifact: artifact,
      trace: _trace(
        provider: provider,
        toolNames: toolNames,
        callTrace: callTrace,
        schemaChars: schemaChars,
        historyCount: recent.length,
        rounds: rounds,
        firstReplyMs: firstReplyMs ?? 0,
        watch: watch,
      ),
    );
  }

  Map<String, dynamic> _boundedToolResult(Map<String, dynamic> data) {
    Object? bounded(Object? value) {
      if (value is String) {
        return value.length > maxToolStringChars
            ? '${value.substring(0, maxToolStringChars)}…'
            : value;
      }
      if (value is List) {
        return value
            .take(maxToolListItems)
            .map<Object?>(bounded)
            .toList(growable: false);
      }
      if (value is Map) {
        return <String, dynamic>{
          for (final MapEntry<Object?, Object?> entry in value.entries)
            if (entry.key is String) entry.key! as String: bounded(entry.value),
        };
      }
      return value;
    }

    return <String, dynamic>{
      for (final MapEntry<String, dynamic> entry in data.entries)
        entry.key: bounded(entry.value),
    };
  }

  AiRequestTrace _trace({
    required String provider,
    required List<String> toolNames,
    required List<AiToolCallTrace> callTrace,
    required int schemaChars,
    required int historyCount,
    required int rounds,
    required int firstReplyMs,
    required Stopwatch watch,
  }) {
    return AiRequestTrace(
      provider: provider,
      model: provider == 'groq'
          ? config.groqModelOrDefault
          : config.geminiModelOrDefault,
      tools: toolNames,
      toolCalls: callTrace,
      toolCount: toolNames.length,
      toolSchemaChars: schemaChars,
      promptChars: system.length,
      historyMessages: historyCount,
      rounds: rounds,
      firstReplyMs: firstReplyMs,
      totalMs: watch.elapsedMilliseconds,
    );
  }
}
