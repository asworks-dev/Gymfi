// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/ai/ai_agent.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/ai/ai_tools.dart';
import 'package:gymfi_flutter/ai/ai_toolbox.dart';
import 'package:gymfi_flutter/models/ai_chat.dart';
import 'package:gymfi_flutter/models/ai_config.dart';
import 'package:gymfi_flutter/models/json_helpers.dart';
import 'package:gymfi_flutter/services/ai_service.dart';
import 'package:gymfi_flutter/screens/ai_chat_screen.dart';
import 'package:gymfi_flutter/screens/home_screen.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/widgets/ai_artifact_card.dart';
import 'package:gymfi_flutter/widgets/ai_mark.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

AiConfig _geminiConfig({bool web = true}) =>
    AiConfig(geminiKey: 'test-key', webSearch: web);

String _geminiText(String text) => jsonEncode(<String, dynamic>{
  'candidates': <Map<String, dynamic>>[
    <String, dynamic>{
      'content': <String, dynamic>{
        'parts': <Map<String, dynamic>>[
          <String, dynamic>{'text': text},
        ],
      },
    },
  ],
});

String _geminiCall(String name, Map<String, dynamic> args) =>
    jsonEncode(<String, dynamic>{
      'candidates': <Map<String, dynamic>>[
        <String, dynamic>{
          'content': <String, dynamic>{
            'parts': <Map<String, dynamic>>[
              <String, dynamic>{
                'functionCall': <String, dynamic>{'name': name, 'args': args},
              },
            ],
          },
        },
      ],
    });

class _StreamClient implements AiChatClient {
  final Completer<AiProviderReply> done = Completer<AiProviderReply>();

  @override
  Future<AiProviderReply> chatRound({
    required AiConfig config,
    required String system,
    required List<AiProviderTurn> turns,
    List<AiToolSpec>? tools,
    void Function(String chunk)? onText,
  }) async {
    onText?.call('First words');
    return done.future;
  }
}

class _DelayedClient implements AiChatClient {
  final Completer<AiProviderReply> reply = Completer<AiProviderReply>();

  @override
  Future<AiProviderReply> chatRound({
    required AiConfig config,
    required String system,
    required List<AiProviderTurn> turns,
    List<AiToolSpec>? tools,
    void Function(String chunk)? onText,
  }) => reply.future;
}

class _ScriptedClient implements AiChatClient {
  _ScriptedClient(this.replies);

  final List<AiProviderReply> replies;
  int index = 0;
  List<AiProviderTurn> lastTurns = <AiProviderTurn>[];

  @override
  Future<AiProviderReply> chatRound({
    required AiConfig config,
    required String system,
    required List<AiProviderTurn> turns,
    List<AiToolSpec>? tools,
    void Function(String chunk)? onText,
  }) async {
    lastTurns = List<AiProviderTurn>.of(turns);
    return replies[index++];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('chats persist, reopen and delete', () async {
    final AppState state = await AppState.bootstrap();
    final AiChat chat = state.startAiChat();
    state.addAiChatMessage(
      chat.id,
      const AiChatMessage(
        id: 'm1',
        role: 'user',
        text: 'Build me a high protein dinner with chicken and rice tonight',
        timestamp: 1000,
      ),
    );
    state.addAiChatMessage(
      chat.id,
      const AiChatMessage(
        id: 'm2',
        role: 'assistant',
        text: 'Here is a plan.',
        timestamp: 2000,
        artifact: AiArtifact(
          kind: 'recipe',
          title: 'Chicken rice bowl',
          data: <String, dynamic>{'calories': 520},
        ),
      ),
    );
    final AiChat saved = state.aiChatById(chat.id)!;
    expect(saved.messages, hasLength(2));
    expect(saved.title.endsWith('…'), isTrue);
    expect(saved.title.length, lessThanOrEqualTo(43));
    expect(saved.messages.last.artifact?.kind, 'recipe');

    await state.persistNow();
    final AppState reloaded = await AppState.bootstrap();
    expect(reloaded.aiChats, hasLength(1));
    expect(reloaded.aiChats.first.messages, hasLength(2));
    expect(
      reloaded.aiChats.first.messages.last.artifact?.title,
      'Chicken rice bowl',
    );

    reloaded.deleteAiChat(chat.id);
    expect(reloaded.aiChats, isEmpty);
  });

  test('Gemini streams text and a later function call', () async {
    final MockClient client = MockClient((http.Request request) async {
      expect(request.url.path, contains(':streamGenerateContent'));
      expect(request.url.query, 'alt=sse');
      expect(request.headers['x-goog-api-key'], 'test-key');
      return http.Response(
        'data: {"candidates":[{"content":{"parts":[{"text":"Hel"}]}}]}\n\n'
        'data: {"candidates":[{"content":{"parts":[{"text":"lo"},'
        '{"functionCall":{"name":"list_vault","args":{}}}]}}]}\n\n',
        200,
        headers: <String, String>{'content-type': 'text/event-stream'},
      );
    });
    final List<String> chunks = <String>[];
    final AiProviderReply reply = await AiService(client: client).chatRound(
      config: _geminiConfig(web: false),
      system: 'system',
      turns: <AiProviderTurn>[AiProviderTurn.user('Hi')],
      onText: chunks.add,
    );

    expect(chunks.join(), 'Hello');
    expect(reply.text, 'Hello');
    expect(reply.calls.single.name, 'list_vault');
    expect(reply.provider, 'gemini');
    expect(reply.firstTokenMs, greaterThanOrEqualTo(0));
  });

  test('Groq streams tool fragments and joins their arguments', () async {
    final MockClient client = MockClient((http.Request request) async {
      final Map<String, dynamic> body = jMap(jsonDecode(request.body));
      expect(body['stream'], isTrue);
      return http.Response(
        'data: {"choices":[{"delta":{"content":"Checking "}}]}\n\n'
        'data: {"choices":[{"delta":{"tool_calls":[{"index":0,'
        '"id":"call_1","function":{"name":"list_","arguments":"{\\"x\\":"}}]}}]}\n\n'
        'data: {"choices":[{"delta":{"tool_calls":[{"index":0,'
        '"function":{"name":"vault","arguments":"1}"}}]}}]}\n\n'
        'data: [DONE]\n\n',
        200,
        headers: <String, String>{'content-type': 'text/event-stream'},
      );
    });
    final List<String> chunks = <String>[];
    final AiProviderReply reply = await AiService(client: client).chatRound(
      config: const AiConfig(groqKey: 'groq-key'),
      system: 'system',
      turns: <AiProviderTurn>[AiProviderTurn.user('Hi')],
      onText: chunks.add,
    );

    expect(chunks.join(), 'Checking ');
    expect(reply.text, 'Checking');
    expect(reply.calls.single.name, 'list_vault');
    expect(reply.calls.single.args['x'], 1);
    expect(reply.provider, 'groq');
  });

  test('Gemini gets every app tool without native search, and a function call parses', () async {
    Map<String, dynamic> body = <String, dynamic>{};
    final MockClient client = MockClient((http.Request request) async {
      body = jMap(jsonDecode(request.body));
      expect(request.url.query, isEmpty);
      expect(request.headers['x-goog-api-key'], 'test-key');
      return http.Response(
        _geminiCall('daily_summary', <String, dynamic>{
          'date': '2026-12-12',
        }).replaceFirst(
          '"functionCall"',
          '"thoughtSignature":"sig-1","functionCall"',
        ),
        200,
      );
    });
    final AiService service = AiService(client: client);

    final AiProviderReply reply = await service.chatRound(
      config: _geminiConfig(),
      system: 'system',
      turns: <AiProviderTurn>[AiProviderTurn.user('What is left today?')],
    );

    expect(reply.provider, 'gemini');
    expect(reply.calls.single.name, 'daily_summary');
    expect(reply.calls.single.args['date'], '2026-12-12');
    expect(reply.calls.single.signature, 'sig-1');

    final Map<String, dynamic> tools = jMap(
      (body['tools'] as List<dynamic>).single,
    );
    expect(tools.containsKey('googleSearch'), isFalse);
    final List<dynamic> declarations =
        tools['functionDeclarations'] as List<dynamic>;
    expect(declarations, hasLength(kAiTools.length));

    // Gemini rejects OBJECT parameters with no properties, so a no-argument
    // tool must omit `parameters` instead of sending `properties: {}`.
    final Map<String, dynamic> noArgs = jMap(
      declarations.firstWhere((dynamic fn) => jMap(fn)['name'] == 'list_vault'),
    );
    expect(noArgs.containsKey('parameters'), isFalse);

    // Gemini's Schema.type is the protobuf enum: OBJECT, ARRAY, NUMBER…
    final Map<String, dynamic> log = jMap(
      declarations.firstWhere((dynamic fn) => jMap(fn)['name'] == 'log_food'),
    );
    final Map<String, dynamic> params = jMap(log['parameters']);
    expect(params['type'], 'OBJECT');
    final Map<String, dynamic> items = jMap(
      jMap(params['properties'])['items'],
    );
    expect(items['type'], 'ARRAY');
    final Map<String, dynamic> item = jMap(items['items']);
    expect(item['type'], 'OBJECT');
    expect(jMap(jMap(item['properties'])['calories'])['type'], 'NUMBER');

    // An empty required list adds nothing to a schema; omit it too.
    final Map<String, dynamic> settings = jMap(
      declarations.firstWhere(
        (dynamic fn) => jMap(fn)['name'] == 'update_settings',
      ),
    );
    expect(jMap(settings['parameters']).containsKey('required'), isFalse);

    expect(body['systemInstruction'], isNotNull);
    expect(jMapList(body['contents']).single['role'], 'user');
    final Map<String, dynamic> generation = jMap(body['generationConfig']);
    expect(generation['maxOutputTokens'], 1024);
    expect(generation.containsKey('thinkingConfig'), isFalse);
  });

  test('tool answers to one model turn share one Gemini content', () async {
    Map<String, dynamic> body = <String, dynamic>{};
    final MockClient client = MockClient((http.Request request) async {
      body = jMap(jsonDecode(request.body));
      return http.Response(_geminiText('Done.'), 200);
    });
    final AiService service = AiService(client: client);

    await service.chatRound(
      config: _geminiConfig(),
      system: 'system',
      turns: <AiProviderTurn>[
        AiProviderTurn.user('Do both.'),
        const AiProviderTurn.assistant('', <AiToolCall>[
          AiToolCall(id: 'a', name: 'list_vault', args: <String, dynamic>{}),
          AiToolCall(id: 'b', name: 'list_recipes', args: <String, dynamic>{}),
        ]),
        const AiProviderTurn.tool(
          toolCallId: 'a',
          toolName: 'list_vault',
          result: <String, dynamic>{'count': 0},
        ),
        const AiProviderTurn.tool(
          toolCallId: 'b',
          toolName: 'list_recipes',
          result: <String, dynamic>{'count': 0},
        ),
      ],
    );

    final List<Map<String, dynamic>> contents = jMapList(body['contents']);
    expect(contents, hasLength(3));
    expect(contents[1]['role'], 'model');
    expect((contents[1]['parts'] as List<dynamic>), hasLength(2));
    expect(contents[2]['role'], 'user');
    expect((contents[2]['parts'] as List<dynamic>), hasLength(2));
  });

  test('Gemini gets a tool signature back on the same part', () async {
    Map<String, dynamic> body = <String, dynamic>{};
    final MockClient client = MockClient((http.Request request) async {
      body = jMap(jsonDecode(request.body));
      return http.Response(_geminiText('Done.'), 200);
    });
    final AiService service = AiService(client: client);

    await service.chatRound(
      config: _geminiConfig(),
      system: 'system',
      turns: <AiProviderTurn>[
        AiProviderTurn.user('What is left?'),
        const AiProviderTurn.assistant('', <AiToolCall>[
          AiToolCall(
            id: 'call-1',
            name: 'daily_summary',
            args: <String, dynamic>{},
            signature: 'sig-1',
          ),
        ]),
        const AiProviderTurn.tool(
          toolCallId: 'call-1',
          toolName: 'daily_summary',
          result: <String, dynamic>{'calories': 1200},
        ),
      ],
    );

    final List<Map<String, dynamic>> contents = jMapList(body['contents']);
    final Map<String, dynamic> assistantPart =
        (contents[1]['parts'] as List<dynamic>).single as Map<String, dynamic>;
    expect(assistantPart['thoughtSignature'], 'sig-1');
    expect(jMap(assistantPart['functionCall'])['id'], 'call-1');
  });

  test('Groq gets the same app tools plus keyless web search', () async {
    Map<String, dynamic> body = <String, dynamic>{};
    final MockClient client = MockClient((http.Request request) async {
      body = jMap(jsonDecode(request.body));
      return http.Response(
        jsonEncode(<String, dynamic>{
          'choices': <Map<String, dynamic>>[
            <String, dynamic>{
              'message': <String, dynamic>{
                'content': '',
                'tool_calls': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 'call_9',
                    'type': 'function',
                    'function': <String, dynamic>{
                      'name': 'log_food',
                      'arguments': jsonEncode(<String, dynamic>{
                        'items': <Map<String, dynamic>>[
                          <String, dynamic>{'name': 'Egg', 'calories': 70},
                        ],
                      }),
                    },
                  },
                ],
              },
            },
          ],
        }),
        200,
      );
    });
    final AiService service = AiService(client: client);

    final AiProviderReply reply = await service.chatRound(
      config: const AiConfig(groqKey: 'groq-key'),
      system: 'system',
      turns: <AiProviderTurn>[AiProviderTurn.user('Log an egg.')],
    );

    expect(reply.provider, 'groq');
    expect(reply.calls.single.id, 'call_9');
    expect(reply.calls.single.name, 'log_food');
    expect(jMapList(reply.calls.single.args['items']).single['name'], 'Egg');
    expect(body.containsKey('search_parameters'), isFalse);
    expect(body.containsKey('web_search'), isFalse);
    final List<dynamic> tools = body['tools'] as List<dynamic>;
    expect(tools.length, kAiTools.length);
    expect(
      tools.map((dynamic tool) {
        final Map<String, dynamic> fn = jMap(
          (tool as Map<String, dynamic>)['function'],
        );
        return fn['name'];
      }),
      contains('web_search'),
    );
    expect(body['tool_choice'], 'auto');
    expect(body['max_tokens'], 800);
    expect(jMapList(body['messages']).first['role'], 'system');
  });

  test('Groq 429 tells the user the 8,000-token minute limit', () async {
    int calls = 0;
    final MockClient client = MockClient((http.Request request) async {
      calls++;
      return http.Response(
        '{"error":{"message":"rate limit"}}',
        429,
        headers: <String, String>{'retry-after': '12'},
      );
    });
    final AiService service = AiService(client: client);

    await expectLater(
      service.chatRound(
        config: const AiConfig(groqKey: 'groq-key'),
        system: 'system',
        turns: <AiProviderTurn>[AiProviderTurn.user('Hi')],
      ),
      throwsA(
        isA<AiException>()
            .having((AiException e) => e.status, 'status', 429)
            .having((AiException e) => e.message, 'message', contains('8,000'))
            .having((AiException e) => e.message, 'message', contains('12s')),
      ),
    );
    expect(calls, 1);
  });

  test('a 400 is reported once and is not retried', () async {
    int calls = 0;
    final MockClient client = MockClient((http.Request request) async {
      calls++;
      return http.Response('{"error":{"message":"bad tools"}}', 400);
    });
    final AiService service = AiService(client: client);

    await expectLater(
      service.chatRound(
        config: _geminiConfig(),
        system: 'system',
        turns: <AiProviderTurn>[AiProviderTurn.user('Hi')],
      ),
      throwsA(
        isA<AiException>()
            .having((AiException e) => e.status, 'status', 400)
            .having(
              (AiException e) => e.message,
              'message',
              contains('bad tools'),
            ),
      ),
    );
    expect(calls, 1);
  });

  test('a 429 is not retried and gives the free-tier reason', () async {
    int calls = 0;
    final MockClient client = MockClient((http.Request request) async {
      calls++;
      return http.Response(
        '{"error":{"message":"quota"}}',
        429,
        headers: <String, String>{'retry-after': '20'},
      );
    });
    final AiService service = AiService(client: client);

    await expectLater(
      service.chatRound(
        config: _geminiConfig(),
        system: 'system',
        turns: <AiProviderTurn>[AiProviderTurn.user('Hi')],
      ),
      throwsA(
        isA<AiException>()
            .having((AiException e) => e.status, 'status', 429)
            .having(
              (AiException e) => e.message,
              'message',
              contains('free limit'),
            ),
      ),
    );
    expect(calls, 1);
  });

  test('Gemini failure falls back to Groq when both keys exist', () async {
    final MockClient client = MockClient((http.Request request) async {
      if (request.url.host.contains('googleapis')) {
        return http.Response('{"error":{"message":"down"}}', 500);
      }
      return http.Response(
        jsonEncode(<String, dynamic>{
          'choices': <Map<String, dynamic>>[
            <String, dynamic>{
              'message': <String, dynamic>{'content': 'From Groq.'},
            },
          ],
        }),
        200,
      );
    });
    final AiService service = AiService(client: client);

    final AiProviderReply reply = await service.chatRound(
      config: const AiConfig(geminiKey: 'g', groqKey: 'k'),
      system: 'system',
      turns: <AiProviderTurn>[AiProviderTurn.user('Hi')],
    );

    expect(reply.provider, 'groq');
    expect(reply.text, 'From Groq.');
  });

  test('tools act on the app data', () async {
    final AppState state = await AppState.bootstrap();
    final AiToolbox toolbox = AiToolbox(
      state: state,
      confirmVaultWrite: (_, _) async => true,
    );

    await toolbox.run('add_vault_food', <String, dynamic>{
      'name': 'Shake',
      'calories': 200,
      'protein': 30,
    });
    expect(state.customFoods, hasLength(1));
    final String foodId = state.customFoods.single.id;

    await toolbox.run('update_vault_food', <String, dynamic>{
      'id': foodId,
      'calories': 220,
    });
    expect(state.customFoods.single.calories, 220);

    await toolbox.run('delete_vault_food', <String, dynamic>{'id': foodId});
    expect(state.customFoods, isEmpty);

    await toolbox.run('create_recipe', <String, dynamic>{
      'name': 'Bowl',
      'ingredients': <Map<String, dynamic>>[
        <String, dynamic>{
          'name': 'Chicken',
          'calories': 300,
          'protein': 50,
          'amount': 150,
          'amountType': 'grams',
        },
      ],
    });
    expect(state.recipes, hasLength(1));
    final String recipeId = state.recipes.single.id;

    await toolbox.run('log_recipe', <String, dynamic>{
      'id': recipeId,
      'servings': 2,
    });
    expect(state.logs.single.calories, 600);
    expect(state.logs.single.protein, 100);

    await toolbox.run('update_recipe', <String, dynamic>{
      'id': recipeId,
      'name': 'Big bowl',
    });
    expect(state.recipes.single.name, 'Big bowl');

    await toolbox.run('delete_recipe', <String, dynamic>{'id': recipeId});
    expect(state.recipes, isEmpty);

    final String logId = state.logs.single.id;
    await toolbox.run('update_food_log', <String, dynamic>{
      'id': logId,
      'calories': 610,
    });
    expect(state.logs.single.calories, 610);

    await toolbox.run('delete_food_log', <String, dynamic>{'id': logId});
    expect(state.logs, isEmpty);
  });

  test('the assistant can delete the food it just logged', () async {
    final AppState state = await AppState.bootstrap();
    final AiToolbox toolbox = AiToolbox(
      state: state,
      confirmVaultWrite: (_, _) async => true,
    );

    final AiToolResult logged = await toolbox.run('log_food', <String, dynamic>{
      'items': <Map<String, dynamic>>[
        <String, dynamic>{
          'name': 'Banana',
          'calories': 105,
          'protein': 1.3,
          'amount': 1,
          'amountType': 'piece',
        },
      ],
    });
    final Map<String, dynamic> item = jMapList(logged.data['items']).single;
    final String id = jStr(item['id']);
    expect(id, isNotEmpty);
    expect(jMapList(logged.data['items']).single['name'], 'Banana');

    final AiToolResult removed = await toolbox.run(
      'delete_food_log',
      <String, dynamic>{'id': id},
    );
    expect(removed.data['deleted'], 'Banana');
    expect(state.logs, isEmpty);
  });

  test('the assistant can change settings after approval', () async {
    final AppState state = await AppState.bootstrap();
    int asks = 0;
    final AiToolbox toolbox = AiToolbox(
      state: state,
      confirmVaultWrite: (String title, String message) async {
        asks++;
        expect(title, 'Change these settings?');
        expect(message, contains('2300'));
        return true;
      },
    );

    final AiToolResult result = await toolbox.run(
      'update_settings',
      <String, dynamic>{
        'name': 'Ardit',
        'daily_calories': 2300,
        'daily_protein': 170,
        'unit_system': 'lb',
      },
    );

    expect(asks, 1);
    expect(result.data['updated'], isTrue);
    expect(state.settings.name, 'Ardit');
    expect(state.settings.dailyCalories, 2300);
    expect(state.settings.dailyProtein, 170);
    expect(state.settings.unitSystem, 'lb');

    final AiToolResult denied = await AiToolbox(
      state: state,
      confirmVaultWrite: (_, _) async => false,
    ).run('update_settings', <String, dynamic>{'daily_calories': 2000});
    expect(denied.data['cancelled'], isTrue);
    expect(state.settings.dailyCalories, 2300);

    final AiToolResult bad = await toolbox.run(
      'update_settings',
      <String, dynamic>{'daily_protein': 5},
    );
    expect(jStr(bad.data['error']), contains('between 20 and 500'));
  });

  test('a recipe update can replace the ingredient list', () async {
    final AppState state = await AppState.bootstrap();
    final AiToolbox toolbox = AiToolbox(
      state: state,
      confirmVaultWrite: (_, _) async => true,
    );
    await toolbox.run('create_recipe', <String, dynamic>{
      'name': 'Bowl',
      'ingredients': <Map<String, dynamic>>[
        <String, dynamic>{'name': 'Rice', 'calories': 200, 'protein': 4},
      ],
    });
    final String id = state.recipes.single.id;

    final AiToolResult result = await toolbox.run(
      'update_recipe',
      <String, dynamic>{
        'id': id,
        'ingredients': <Map<String, dynamic>>[
          <String, dynamic>{
            'name': 'Chicken',
            'calories': 300,
            'protein': 50,
            'amount': 150,
            'amountType': 'grams',
          },
          <String, dynamic>{
            'name': 'Rice',
            'calories': 200,
            'protein': 4,
            'amount': 100,
            'amountType': 'grams',
          },
        ],
      },
    );

    expect(result.data['updated'], 'Bowl');
    expect(state.recipes.single.ingredients, hasLength(2));
    expect(state.recipes.single.ingredients.first.name, 'Chicken');
    expect(state.recipes.single.ingredients.first.protein, 50);
  });

  testWidgets('the home card carries the new AI mark', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final AppState state = await AppState.bootstrap();

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: const MaterialApp(home: Scaffold(body: HomeScreen())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('AI Assistant'), findsOneWidget);
    expect(find.byType(AiMark), findsOneWidget);
  });

  testWidgets('the chat screen sends a typed message', (
    WidgetTester tester,
  ) async {
    final AppState state = await AppState.bootstrap();
    state.saveAiConfig(const AiConfig(geminiKey: 'test-key'));
    final _ScriptedClient client = _ScriptedClient(<AiProviderReply>[
      const AiProviderReply(
        text: 'Hello there.',
        calls: <AiToolCall>[],
        provider: 'gemini',
      ),
    ]);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(home: AiChatScreen(client: client)),
      ),
    );
    await tester.pump();

    expect(find.text('How can I help?'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('ai-close')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('ai-mic')), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Hi');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('ai-send')));
    await tester.pumpAndSettle();

    expect(find.text('Hello there.'), findsOneWidget);
    expect(state.aiChats, hasLength(1));
    expect(state.aiChats.single.messages, hasLength(2));
  });

  testWidgets('the model pill is compact and keeps the buttons apart', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await AppState.bootstrap();
    state.saveAiConfig(const AiConfig(geminiKey: 'test-key'));

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          home: AiChatScreen(client: _ScriptedClient(<AiProviderReply>[])),
        ),
      ),
    );
    await tester.pump();

    final Rect pill = tester.getRect(
      find.byKey(const ValueKey<String>('ai-model')),
    );
    final Rect mic = tester.getRect(
      find.byKey(const ValueKey<String>('ai-mic')),
    );
    final Rect send = tester.getRect(
      find.byKey(const ValueKey<String>('ai-send')),
    );
    final Rect field = tester.getRect(
      find.byKey(const ValueKey<String>('ai-input')),
    );

    expect(pill.width, lessThanOrEqualTo(140));
    expect(pill.height, lessThanOrEqualTo(36));
    expect(mic.left - pill.right, greaterThanOrEqualTo(20));
    expect(send.left - mic.right, greaterThanOrEqualTo(8));
    // Three comfortable lines while empty, not the old one-line box.
    expect(field.height, greaterThanOrEqualTo(80));
    expect(field.height, lessThan(160));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the composer field is 48 dp and fits a narrow phone', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppState state = await AppState.bootstrap();
    state.saveAiConfig(const AiConfig(geminiKey: 'test-key'));

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          home: AiChatScreen(client: _ScriptedClient(<AiProviderReply>[])),
        ),
      ),
    );
    await tester.pump();

    final Rect field = tester.getRect(
      find.byKey(const ValueKey<String>('ai-input')),
    );
    expect(field.height, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });

  testWidgets('streamed words appear before the answer finishes', (
    WidgetTester tester,
  ) async {
    final AppState state = await AppState.bootstrap();
    state.saveAiConfig(const AiConfig(geminiKey: 'test-key'));
    final _StreamClient client = _StreamClient();

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(home: AiChatScreen(client: client)),
      ),
    );
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'Hi');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('ai-send')));
    await tester.pump();

    expect(find.textContaining('First words'), findsOneWidget);
    client.done.complete(
      const AiProviderReply(
        text: 'First words complete.',
        calls: <AiToolCall>[],
        provider: 'gemini',
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.text('First words complete.'), findsOneWidget);
    expect(find.textContaining('▍'), findsNothing);
  });

  testWidgets('a slow answer can be stopped and a late reply is ignored', (
    WidgetTester tester,
  ) async {
    final AppState state = await AppState.bootstrap();
    state.saveAiConfig(const AiConfig(geminiKey: 'test-key'));
    final _DelayedClient client = _DelayedClient();

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(home: AiChatScreen(client: client)),
      ),
    );
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'Hi');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('ai-send')));
    await tester.pump();

    expect(find.byKey(const ValueKey<String>('ai-stop')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const ValueKey<String>('ai-stop')));
    await tester.pump();
    expect(find.text('Answer stopped.'), findsOneWidget);
    expect(state.aiChats.single.messages, hasLength(1));

    client.reply.complete(
      const AiProviderReply(
        text: 'Late answer.',
        calls: <AiToolCall>[],
        provider: 'gemini',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Late answer.'), findsNothing);
    expect(state.aiChats.single.messages, hasLength(1));
  });

  testWidgets('the last prompt can be copied', (WidgetTester tester) async {
    final AppState state = await AppState.bootstrap();
    state.saveAiConfig(const AiConfig(geminiKey: 'test-key'));
    final AiChat chat = state.startAiChat();
    state.addAiChatMessage(
      chat.id,
      AiChatMessage(
        id: 'm1',
        role: 'user',
        text: 'Log 2 eggs and 40 g of oats',
        timestamp: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (
          MethodCall call,
        ) async {
          if (call.method == 'Clipboard.setData') {
            copied =
                (call.arguments as Map<Object?, Object?>)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          home: AiChatScreen(
            chatId: chat.id,
            client: _ScriptedClient(<AiProviderReply>[]),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey<String>('ai-copy-last')));
    await tester.pump();

    expect(copied, 'Log 2 eggs and 40 g of oats');

    // Let the debounced save and the snackbar timer finish before teardown.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('the chat back control is an arrow', (WidgetTester tester) async {
    final AppState state = await AppState.bootstrap();
    state.saveAiConfig(const AiConfig(geminiKey: 'test-key'));

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          home: AiChatScreen(client: _ScriptedClient(<AiProviderReply>[])),
        ),
      ),
    );
    await tester.pump();

    expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsNothing);
  });

  testWidgets('the chat actions sit under the back arrow', (
    WidgetTester tester,
  ) async {
    final AppState state = await AppState.bootstrap();
    state.saveAiConfig(const AiConfig(geminiKey: 'test-key'));

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          home: AiChatScreen(client: _ScriptedClient(<AiProviderReply>[])),
        ),
      ),
    );
    await tester.pump();

    final Offset back = tester.getCenter(
      find.byKey(const ValueKey<String>('ai-close')),
    );
    final Offset menu = tester.getCenter(
      find.byKey(const ValueKey<String>('ai-menu')),
    );
    final Offset plus = tester.getCenter(
      find.byKey(const ValueKey<String>('ai-new-chat')),
    );

    expect(menu.dy, greaterThan(back.dy + 20));
    expect(plus.dy, closeTo(menu.dy, 0.5));
    expect(menu.dx, lessThan(80));
    expect(plus.dx, lessThan(140));
    expect(find.byIcon(Icons.menu_open_rounded), findsOneWidget);
    expect(find.byIcon(Icons.view_sidebar_outlined), findsNothing);
  });

  testWidgets('the chat panel opens, lists chats and reopens one', (
    WidgetTester tester,
  ) async {
    final AppState state = await AppState.bootstrap();
    state.saveAiConfig(const AiConfig(geminiKey: 'test-key'));
    final AiChat chat = state.startAiChat();
    state.addAiChatMessage(
      chat.id,
      AiChatMessage(
        id: 'm1',
        role: 'user',
        text: 'My saved chat message',
        timestamp: DateTime.now().millisecondsSinceEpoch,
      ),
    );

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          home: AiChatScreen(client: _ScriptedClient(<AiProviderReply>[])),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey<String>('ai-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Chats'), findsOneWidget);
    expect(find.byKey(ValueKey<String>('ai-chat-${chat.id}')), findsOneWidget);

    await tester.tap(find.byKey(ValueKey<String>('ai-chat-${chat.id}')));
    await tester.pumpAndSettle();

    expect(find.text('My saved chat message'), findsOneWidget);
    expect(find.text('Chats'), findsNothing);
  });

  testWidgets('the panel deletes a chat after confirmation', (
    WidgetTester tester,
  ) async {
    final AppState state = await AppState.bootstrap();
    state.saveAiConfig(const AiConfig(geminiKey: 'test-key'));
    final AiChat chat = state.startAiChat();
    state.addAiChatMessage(
      chat.id,
      AiChatMessage(
        id: 'm1',
        role: 'user',
        text: 'Delete me',
        timestamp: DateTime.now().millisecondsSinceEpoch,
      ),
    );

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          home: AiChatScreen(client: _ScriptedClient(<AiProviderReply>[])),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey<String>('ai-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete chat'));
    await tester.pumpAndSettle();

    expect(find.text('Delete chat?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(state.aiChats, isEmpty);
    expect(find.text('No chats yet'), findsOneWidget);
  });

  testWidgets('the model pill switches model and keeps it', (
    WidgetTester tester,
  ) async {
    final AppState state = await AppState.bootstrap();
    state.saveAiConfig(const AiConfig(geminiKey: 'g'));

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          home: AiChatScreen(client: _ScriptedClient(<AiProviderReply>[])),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey<String>('ai-model')));
    await tester.pumpAndSettle();
    expect(find.text('MODEL'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('ai-provider-gemini')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        const ValueKey<String>('ai-model-option-gemini-3.5-flash-lite'),
      ),
    );
    await tester.pumpAndSettle();

    expect(state.aiConfig.preferredProvider, 'gemini');
    expect(state.aiConfig.geminiModel, 'gemini-3.5-flash-lite');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('ai-model')),
        matching: find.textContaining('gemini-3.5-flash-lite'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the key banner opens the API keys page', (
    WidgetTester tester,
  ) async {
    final AppState state = await AppState.bootstrap();

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          home: AiChatScreen(client: _ScriptedClient(<AiProviderReply>[])),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey<String>('ai-key-banner')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('api-keys-page')), findsOneWidget);
  });

  testWidgets('a saved chat has a plain title header, no logo', (
    WidgetTester tester,
  ) async {
    final AppState state = await AppState.bootstrap();
    state.saveAiConfig(const AiConfig(geminiKey: 'g'));
    final AiChat chat = state.startAiChat();
    final int now = DateTime.now().millisecondsSinceEpoch;
    state.addAiChatMessage(
      chat.id,
      AiChatMessage(id: 'm1', role: 'user', text: 'Hi', timestamp: now),
    );
    state.addAiChatMessage(
      chat.id,
      AiChatMessage(
        id: 'm2',
        role: 'assistant',
        text: 'Hello.',
        timestamp: now + 1,
      ),
    );

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          home: AiChatScreen(
            chatId: chat.id,
            client: _ScriptedClient(<AiProviderReply>[]),
          ),
        ),
      ),
    );
    await tester.pump();

    // The owner asked for a calm header: title only, no logo or status line.
    expect(find.byType(AiMark), findsNothing);
    expect(find.byKey(const ValueKey<String>('ai-title')), findsOneWidget);
    expect(find.text('GymFi AI'), findsOneWidget);

    // Let the debounced state save finish before the tree is disposed.
    await tester.pump(const Duration(milliseconds: 250));
  });

  testWidgets('the chat copy is short', (WidgetTester tester) async {
    final AppState state = await AppState.bootstrap();

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          home: AiChatScreen(client: _ScriptedClient(<AiProviderReply>[])),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('How can I help?'), findsOneWidget);
    expect(find.text('Connect a key'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('ai-title')), findsOneWidget);
    expect(find.textContaining('ADD A GEMINI'), findsNothing);
    expect(
      find.text('AI can make mistakes. Check important numbers.'),
      findsOneWidget,
    );
  });

  test(
    'the agent runs a tool, feeds it back, and keeps the artifact',
    () async {
      final AppState state = await AppState.bootstrap();
      final _ScriptedClient client = _ScriptedClient(<AiProviderReply>[
        const AiProviderReply(
          text: '',
          provider: 'gemini',
          calls: <AiToolCall>[
            AiToolCall(
              id: '',
              name: 'log_food',
              args: <String, dynamic>{
                'items': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'name': 'Egg',
                    'calories': 70,
                    'protein': 6,
                    'amount': 2,
                    'amountType': 'piece',
                  },
                ],
              },
            ),
          ],
        ),
        const AiProviderReply(
          text: 'Two eggs are in your diary.',
          calls: <AiToolCall>[],
          provider: 'gemini',
        ),
      ]);
      final AiAgent agent = AiAgent(
        client: client,
        toolbox: AiToolbox(
          state: state,
          confirmVaultWrite: (_, _) async => true,
        ),
        config: _geminiConfig(),
        system: 'system',
      );

      final AiExchange exchange = await agent.ask(
        history: const <AiChatMessage>[],
        userText: 'Log 2 eggs',
      );

      expect(exchange.text, 'Two eggs are in your diary.');
      expect(exchange.artifact?.kind, 'logged');
      expect(exchange.trace.toolCalls.single.name, 'log_food');
      expect(exchange.trace.toolCalls.single.ms, greaterThanOrEqualTo(0));
      expect(state.logs, hasLength(1));
      expect(state.logs.single.name, 'Egg');
      expect(state.logs.single.calories, 70);
      expect(client.index, 2);

      // Round two must contain the assistant tool call and its result. Gemini
      // left the id empty, so the app must not invent one.
      final List<AiProviderTurn> turns = client.lastTurns;
      expect(turns, hasLength(3));
      expect(turns[1].calls.single.id, isEmpty);
      expect(turns[2].role, 'tool');
      expect(turns[2].toolCallId, isEmpty);
      expect(turns[2].result?['logged'], 1);
    },
  );

  test('the agent stops at its round cap instead of looping', () async {
    final AppState state = await AppState.bootstrap();
    final List<AiProviderReply> replies = <AiProviderReply>[
      for (int i = 0; i < AiAgent.maxRounds; i++)
        const AiProviderReply(
          text: '',
          provider: 'gemini',
          calls: <AiToolCall>[
            AiToolCall(id: '', name: 'list_vault', args: <String, dynamic>{}),
          ],
        ),
    ];
    final AiAgent agent = AiAgent(
      client: _ScriptedClient(replies),
      toolbox: AiToolbox(state: state, confirmVaultWrite: (_, _) async => true),
      config: _geminiConfig(),
      system: 'system',
    );

    final AiExchange exchange = await agent.ask(
      history: const <AiChatMessage>[],
      userText: 'Look at my vault',
    );

    expect(exchange.text, contains('could not finish'));
    expect(exchange.artifact?.kind, 'vault');
  });

  testWidgets('the artifact card draws a day summary', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AiArtifactCard(
            artifact: const AiArtifact(
              kind: 'summary',
              title: 'Day summary',
              data: <String, dynamic>{
                'totals': <String, dynamic>{
                  'calories': 1200,
                  'protein': 80,
                  'carbs': 120,
                  'fats': 40,
                  'sodium': 1500,
                },
                'targets': <String, dynamic>{'calories': 2200, 'protein': 160},
                'left': <String, dynamic>{'calories': 1000, 'protein': 80},
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('DAY SUMMARY'), findsOneWidget);
    expect(find.text('1000'), findsOneWidget);
    expect(find.text('KCAL LEFT'), findsOneWidget);
  });
}
