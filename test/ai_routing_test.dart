// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/ai/ai_agent.dart';
import 'package:gymfi_flutter/ai/ai_prompt.dart';
import 'package:gymfi_flutter/ai/ai_tools.dart';
import 'package:gymfi_flutter/ai/ai_toolbox.dart';
import 'package:gymfi_flutter/ai/tool_router.dart';
import 'package:gymfi_flutter/models/ai_chat.dart';
import 'package:gymfi_flutter/models/ai_config.dart';
import 'package:gymfi_flutter/models/json_helpers.dart';
import 'package:gymfi_flutter/services/ai_service.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TextClient implements AiChatClient {
  int calls = 0;
  int lastToolCount = 0;
  List<AiProviderTurn> lastTurns = <AiProviderTurn>[];

  @override
  Future<AiProviderReply> chatRound({
    required AiConfig config,
    required String system,
    required List<AiProviderTurn> turns,
    List<AiToolSpec>? tools,
    void Function(String chunk)? onText,
  }) async {
    calls++;
    lastToolCount = tools?.length ?? kAiTools.length;
    lastTurns = List<AiProviderTurn>.of(turns);
    return const AiProviderReply(
      text: 'Short answer.',
      calls: <AiToolCall>[],
      provider: 'gemini',
    );
  }
}

class _SwitchClient implements AiChatClient {
  int calls = 0;
  final List<String> primaryProviders = <String>[];

  @override
  Future<AiProviderReply> chatRound({
    required AiConfig config,
    required String system,
    required List<AiProviderTurn> turns,
    List<AiToolSpec>? tools,
    void Function(String chunk)? onText,
  }) async {
    calls++;
    primaryProviders.add(config.primaryProvider);
    if (calls == 1) {
      return const AiProviderReply(
        text: '',
        provider: 'groq',
        calls: <AiToolCall>[
          AiToolCall(id: 'c1', name: 'list_vault', args: <String, dynamic>{}),
        ],
      );
    }
    return const AiProviderReply(
      text: 'Done.',
      provider: 'groq',
      calls: <AiToolCall>[],
    );
  }
}

List<String> _names(List<AiToolSpec> tools) =>
    tools.map((AiToolSpec tool) => tool.name).toList(growable: false);

List<String> get _allNames => _names(kAiTools);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('every request gets every data tool', () {
    for (final String message in <String>[
      'Hi, how are you?',
      'What can you do?',
      'Log 2 eggs',
      'Remove the banana you logged',
      'Show my oat recipe',
      'Scan this barcode',
      'Change my calorie target',
    ]) {
      expect(_names(selectAiTools(message)), _allNames, reason: message);
    }
  });

  test('web search is on unless the user turns it off', () {
    expect(_names(selectAiTools('Hi')), contains('web_search'));

    final List<String> off = _names(selectAiTools('Hi', web: false));
    expect(off, isNot(contains('web_search')));
    expect(off, containsAll(<String>['list_vault', 'delete_food_log']));
  });

  test('the tool schema fits inside the Groq free-tier budget', () {
    final int full = jsonEncode(
      kAiTools.map((AiToolSpec tool) => tool.toOpenAi()).toList(),
    ).length;
    final int compact = jsonEncode(
      kAiTools.map((AiToolSpec tool) => tool.toOpenAi(compact: true)).toList(),
    ).length;

    expect(full, lessThan(10500));
    expect(compact, lessThan(6500));
    expect(compact, lessThan(full));
    expect(AiAgent.maxRounds, 3);
    expect(AiAgent.maxGroqRounds, 2);
    expect(AiAgent.maxHistoryMessages, 6);
    expect(AiAgent.maxHistoryChars, 1200);
  });

  test('the compact schema still names every tool and keeps types', () {
    final List<Map<String, dynamic>> functions = <Map<String, dynamic>>[
      for (final AiToolSpec tool in kAiTools)
        jMap(tool.toOpenAi(compact: true)['function']),
    ];
    expect(
      functions.map((Map<String, dynamic> fn) => fn['name']),
      containsAll(_allNames),
    );
    final Map<String, dynamic> log = functions.firstWhere(
      (Map<String, dynamic> fn) => fn['name'] == 'log_food',
    );
    final Map<String, dynamic> params = jMap(log['parameters']);
    expect(params['type'], 'object');
    expect(jMap(params['properties']).containsKey('items'), isTrue);
    final Map<String, dynamic> item = jMap(
      jMap(jMap(params['properties'])['items'])['items'],
    );
    final Map<String, dynamic> props = jMap(item['properties']);
    // Compact prose must never truncate a real argument name.
    expect(props.containsKey('amountType'), isTrue);
    expect(props.containsKey('calories'), isTrue);
  });

  test('the agent sends the complete tool set and records a trace', () async {
    final AppState state = await AppState.bootstrap();
    final _TextClient client = _TextClient();
    final AiAgent agent = AiAgent(
      client: client,
      toolbox: AiToolbox(state: state, confirmVaultWrite: (_, _) async => true),
      config: const AiConfig(geminiKey: 'test-key'),
      system: 'system prompt',
    );

    final AiExchange exchange = await agent.ask(
      history: const <AiChatMessage>[],
      userText: 'What can you do?',
    );

    expect(exchange.text, 'Short answer.');
    expect(exchange.trace.toolCount, kAiTools.length);
    expect(exchange.trace.tools, contains('list_vault'));
    expect(exchange.trace.tools, contains('delete_food_log'));
    expect(exchange.trace.tools, contains('lookup_barcode'));
    expect(exchange.trace.tools, contains('update_settings'));
    expect(client.lastToolCount, kAiTools.length);
    expect(exchange.trace.toolCalls, isEmpty);
    expect(exchange.trace.promptChars, 'system prompt'.length);
    expect(exchange.trace.historyMessages, 0);
    expect(exchange.trace.rounds, 1);
    expect(exchange.trace.firstReplyMs, greaterThanOrEqualTo(0));
    expect(exchange.trace.totalMs, greaterThanOrEqualTo(0));
    expect(exchange.trace.provider, 'gemini');
    expect(exchange.trace.model, AiConfig.defaultGeminiModel);
  });

  test('a fallback provider stays primary for the next tool round', () async {
    final AppState state = await AppState.bootstrap();
    final _SwitchClient client = _SwitchClient();
    final AiAgent agent = AiAgent(
      client: client,
      toolbox: AiToolbox(state: state, confirmVaultWrite: (_, _) async => true),
      config: const AiConfig(geminiKey: 'g', groqKey: 'q'),
      system: 'system',
    );

    final AiExchange exchange = await agent.ask(
      history: const <AiChatMessage>[],
      userText: 'What is in my Vault?',
    );

    expect(exchange.text, 'Done.');
    expect(client.primaryProviders, <String>['gemini', 'groq']);
  });

  test('history is trimmed to the last six messages', () async {
    final AppState state = await AppState.bootstrap();
    final _TextClient client = _TextClient();
    final AiAgent agent = AiAgent(
      client: client,
      toolbox: AiToolbox(state: state, confirmVaultWrite: (_, _) async => true),
      config: const AiConfig(geminiKey: 'test-key'),
      system: 'system',
    );

    await agent.ask(
      history: <AiChatMessage>[
        for (int i = 0; i < 14; i++)
          AiChatMessage(
            id: 'm$i',
            role: i.isEven ? 'user' : 'assistant',
            text: 'message $i',
            timestamp: i,
          ),
      ],
      userText: 'Hi',
    );

    expect(client.lastTurns, hasLength(7));
    expect(client.lastTurns.first.text, 'message 8');
  });

  test(
    'the prompt names every capability and the nutrition-first rule',
    () async {
      final AppState state = await AppState.bootstrap();
      final String prompt = buildAiSystemPrompt(state);

      expect(prompt.length, lessThan(4200));
      for (final String capability in <String>[
        'list_food_logs',
        'delete_food_log',
        'list_vault',
        'add_vault_food',
        'delete_vault_food',
        'list_recipes',
        'delete_recipe',
        'lookup_barcode',
        'daily_summary',
        'web_search',
        'update_settings',
      ]) {
        expect(prompt, contains(capability), reason: capability);
      }
      expect(prompt, contains('PRIMARY JOB IS NUTRITION'));
      expect(prompt, contains('Never say you do not have access'));
      expect(prompt, contains('internet'));
      expect(prompt, contains('ask if they really want to'));
      expect(prompt, contains('continue with the unrelated task'));
      expect(prompt, contains('do not start the unrelated task yet'));
    },
  );
}
