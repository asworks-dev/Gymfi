// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/models/ai_config.dart';
import 'package:gymfi_flutter/models/custom_food.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/recipe.dart';
import 'package:gymfi_flutter/services/ai_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const AiConfig _gemini = AiConfig(geminiKey: 'gem-key');
const AiConfig _groq = AiConfig(groqKey: 'groq-key');
const AiConfig _both = AiConfig(geminiKey: 'gem-key', groqKey: 'groq-key');

String _geminiBody(String text) => jsonEncode(<String, dynamic>{
  'candidates': <dynamic>[
    <String, dynamic>{
      'content': <String, dynamic>{
        'parts': <dynamic>[
          <String, dynamic>{'text': text},
        ],
      },
    },
  ],
});

String _groqBody(String text) => jsonEncode(<String, dynamic>{
  'choices': <dynamic>[
    <String, dynamic>{
      'message': <String, dynamic>{'role': 'assistant', 'content': text},
    },
  ],
});

void main() {
  setUp(AiService.clearModelCache);

  group('parseMeal', () {
    test('uses the configured Gemini model, key header and parses every item', () async {
      late http.Request seen;
      final AiService service = AiService(
        client: MockClient((http.Request request) async {
          seen = request;
          return http.Response(
            _geminiBody(
              '[{"name":"Egg","amount":2,"amountType":"piece","calories":140},'
              '{"name":"Toast","amount":2,"amountType":"slice","calories":160}]',
            ),
            200,
          );
        }),
      );

      final List<FoodDraft> drafts = await service.parseMeal(
        input: '2 eggs and 2 toasts',
        config: _gemini.copyWith(geminiModel: 'gemini-3.5-flash-lite'),
        customFoods: const <CustomFood>[],
        recipes: const <Recipe>[],
      );

      expect(
        seen.url.toString(),
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent',
      );
      expect(seen.headers['x-goog-api-key'], 'gem-key');
      expect(drafts.map((FoodDraft d) => d.name), <String>['Egg', 'Toast']);
    });

    test('a Groq-only setup calls Groq directly, never Gemini', () async {
      final List<String> hosts = <String>[];
      late http.Request seen;
      final AiService service = AiService(
        client: MockClient((http.Request request) async {
          seen = request;
          hosts.add(request.url.host);
          return http.Response(
            _groqBody(
              '[{"name":"Rice","amount":200,"amountType":"grams","calories":260}]',
            ),
            200,
          );
        }),
      );

      final List<FoodDraft> drafts = await service.parseMeal(
        input: '200g rice',
        config: _groq.copyWith(groqModel: 'openai/gpt-oss-120b'),
        customFoods: const <CustomFood>[],
        recipes: const <Recipe>[],
      );

      expect(hosts, <String>['api.groq.com']);
      expect(
        seen.url.toString(),
        'https://api.groq.com/openai/v1/chat/completions',
      );
      expect(seen.headers['Authorization'], 'Bearer groq-key');
      expect(seen.body, contains('openai/gpt-oss-120b'));
      expect(seen.body, isNot(contains('web_search')));
      expect(drafts.single.name, 'Rice');
    });

    test('Groq is retried automatically when Gemini fails', () async {
      final List<String> hosts = <String>[];
      final AiService service = AiService(
        client: MockClient((http.Request request) async {
          hosts.add(request.url.host);
          if (request.url.host == 'generativelanguage.googleapis.com') {
            return http.Response('{}', 401);
          }
          return http.Response(
            _groqBody(
              '[{"name":"Oats","amount":1,"amountType":"bowl","calories":320}]',
            ),
            200,
          );
        }),
      );

      final List<FoodDraft> drafts = await service.parseMeal(
        input: 'a bowl of oats',
        config: _both,
        customFoods: const <CustomFood>[],
        recipes: const <Recipe>[],
      );

      expect(hosts, <String>[
        'generativelanguage.googleapis.com',
        'api.groq.com',
      ]);
      expect(drafts.single.name, 'Oats');
    });

    test('reports both providers when the fallback also fails', () async {
      final AiService service = AiService(
        client: MockClient((_) async => http.Response('{}', 401)),
      );
      await expectLater(
        service.parseMeal(
          input: 'eggs',
          config: _both,
          customFoods: const <CustomFood>[],
          recipes: const <Recipe>[],
        ),
        throwsA(
          isA<AiException>().having(
            (AiException e) => e.message,
            'message',
            allOf(
              contains('Gemini failed'),
              contains('Groq fallback also failed'),
            ),
          ),
        ),
      );
    });

    test('explains how to add a key when none is configured', () async {
      final AiService service = AiService(
        client: MockClient((_) async => http.Response('', 500)),
      );
      await expectLater(
        service.parseMeal(
          input: 'eggs',
          config: const AiConfig(),
          customFoods: const <CustomFood>[],
          recipes: const <Recipe>[],
        ),
        throwsA(
          isA<AiException>().having(
            (AiException e) => e.message,
            'message',
            contains('Settings'),
          ),
        ),
      );
    });

    test('maps a rejected key to an actionable message', () async {
      final AiService service = AiService(
        client: MockClient((_) async => http.Response('{}', 401)),
      );
      await expectLater(
        service.parseMeal(
          input: 'eggs',
          config: _gemini,
          customFoods: const <CustomFood>[],
          recipes: const <Recipe>[],
        ),
        throwsA(
          isA<AiException>().having(
            (AiException e) => e.message,
            'message',
            contains('rejected that key'),
          ),
        ),
      );
    });
  });

  group('Groq model discovery', () {
    test(
      'reads the live list, drops non-chat models and marks free ids',
      () async {
        late http.Request seen;
        final AiService service = AiService(
          client: MockClient((http.Request request) async {
            seen = request;
            return http.Response(
              jsonEncode(<String, dynamic>{
                'data': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 'openai/gpt-oss-120b',
                    'active': true,
                  },
                  <String, dynamic>{'id': 'openai/gpt-oss-20b', 'active': true},
                  <String, dynamic>{'id': 'qwen/qwen3.8-27b', 'active': true},
                  <String, dynamic>{'id': 'whisper-large-v3', 'active': true},
                  <String, dynamic>{'id': 'old-model', 'active': false},
                ],
              }),
              200,
            );
          }),
        );

        final GroqModelCatalog catalog = await service.groqModels('gsk_test');

        expect(seen.url.toString(), 'https://api.groq.com/openai/v1/models');
        expect(seen.headers['Authorization'], 'Bearer gsk_test');
        expect(catalog.fromKey, isTrue);
        expect(catalog.error, isEmpty);
        expect(catalog.models.map((GroqModelInfo model) => model.id), <String>[
          'openai/gpt-oss-120b',
          'openai/gpt-oss-20b',
          'qwen/qwen3.8-27b',
        ]);
        expect(
          catalog.models.every((GroqModelInfo model) => model.free),
          isTrue,
        );
      },
    );

    test(
      'a rejected key explains the failure and keeps a fallback list',
      () async {
        final AiService service = AiService(
          client: MockClient((_) async => http.Response('{}', 401)),
        );
        final GroqModelCatalog catalog = await service.groqModels('bad');
        expect(catalog.fromKey, isFalse);
        expect(catalog.error, contains('rejected that key'));
        expect(catalog.models, isNotEmpty);
        expect(catalog.models.first.id, AiConfig.defaultGroqModel);
      },
    );

    test('no key means no request', () async {
      int calls = 0;
      final AiService service = AiService(
        client: MockClient((_) async {
          calls++;
          return http.Response('{}', 200);
        }),
      );
      final GroqModelCatalog catalog = await service.groqModels('  ');
      expect(calls, 0);
      expect(catalog.models, isEmpty);
      expect(catalog.error, contains('key'));
    });
  });

  group('testConnection', () {
    test('proves the Gemini model with a tiny generate call', () async {
      late http.Request seen;
      final AiService service = AiService(
        client: MockClient((http.Request request) async {
          seen = request;
          return http.Response(_geminiBody('OK'), 200);
        }),
      );
      final String message = await service.testConnection(_gemini, 'gemini');
      expect(message, 'Gemini OK · gemini-flash-lite-latest');
      expect(
        seen.url.toString(),
        contains('gemini-flash-lite-latest:generateContent'),
      );
    });

    test('reports a bad Groq model', () async {
      final AiService service = AiService(
        client: MockClient((_) async => http.Response('{}', 404)),
      );
      await expectLater(
        service.testConnection(_groq, 'groq'),
        throwsA(
          isA<AiException>().having(
            (AiException e) => e.message,
            'message',
            contains('model'),
          ),
        ),
      );
    });
  });
}
