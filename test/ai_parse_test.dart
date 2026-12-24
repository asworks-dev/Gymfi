// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/models/custom_food.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/recipe.dart';
import 'package:gymfi_flutter/services/ai_service.dart';

void main() {
  group('parseEntries', () {
    test('reads a plain JSON array', () {
      final List<FoodDraft> drafts = AiService.parseEntries(
        '[{"name":"Egg","amount":2,"amountType":"piece","calories":140,'
        '"protein":12,"carbs":0,"fats":10,"sodium":140}]',
      );
      expect(drafts, hasLength(1));
      expect(drafts.single.name, 'Egg');
      expect(drafts.single.amount, 2);
      expect(drafts.single.calories, 140);
    });

    test('ignores markdown fences and surrounding prose', () {
      final List<FoodDraft> drafts = AiService.parseEntries(
        'Sure! Here is the log:\n```json\n'
        '[{"name":"Rice","amount":200,"amountType":"grams","calories":260,"protein":5,'
        '"carbs":56,"fats":1,"sodium":2}]\n```\nEnjoy.',
      );
      expect(drafts, hasLength(1));
      expect(drafts.single.name, 'Rice');
      expect(drafts.single.carbs, 56);
    });

    test('keeps multiple entries in order', () {
      final List<FoodDraft> drafts = AiService.parseEntries(
        '[{"name":"A","amount":1,"amountType":"x","calories":1},'
        '{"name":"B","amount":1,"amountType":"x","calories":2}]',
      );
      expect(drafts.map((FoodDraft d) => d.name), <String>['A', 'B']);
    });

    test('throws a readable error when there is no array', () {
      expect(
        () => AiService.parseEntries('I could not understand that.'),
        throwsA(isA<AiException>()),
      );
    });

    test('throws when the array is empty', () {
      expect(() => AiService.parseEntries('[]'), throwsA(isA<AiException>()));
    });

    test('throws when the array is malformed JSON', () {
      expect(
        () => AiService.parseEntries('[{"name": "Egg",}]'),
        throwsA(isA<AiException>()),
      );
    });

    test('defaults missing numeric fields to zero', () {
      final List<FoodDraft> drafts =
          AiService.parseEntries('[{"name":"Water"}]');
      expect(drafts.single.calories, 0);
      expect(drafts.single.amount, 1);
      expect(drafts.single.amountType, 'serving');
    });
  });

  group('textFromResponse', () {
    test('concatenates every part', () {
      final String text = AiService.textFromResponse(<String, dynamic>{
        'candidates': <dynamic>[
          <String, dynamic>{
            'content': <String, dynamic>{
              'parts': <dynamic>[
                <String, dynamic>{'text': 'Hello '},
                <String, dynamic>{'text': 'world'},
              ],
            },
          },
        ],
      });
      expect(text, 'Hello world');
    });

    test('throws when the model returned nothing', () {
      expect(
        () => AiService.textFromResponse(<String, dynamic>{'candidates': <dynamic>[]}),
        throwsA(isA<AiException>()),
      );
    });

    test('returns an empty string when there are no parts', () {
      expect(
        AiService.textFromResponse(<String, dynamic>{
          'candidates': <dynamic>[
            <String, dynamic>{
              'content': <String, dynamic>{'parts': <dynamic>[]},
            },
          ],
        }),
        '',
      );
    });
  });

  group('buildMealPrompt', () {
    test('embeds the user text and the vault context', () {
      final String prompt = AiService.buildMealPrompt(
        'I ate 3 eggs',
        const <CustomFood>[],
        const <Recipe>[],
      );
      expect(prompt.contains('I ate 3 eggs'), isTrue);
      expect(prompt.contains('Custom Foods in User\'s Database'), isTrue);
      expect(prompt.contains('Only return the array'), isTrue);
    });
  });
}
