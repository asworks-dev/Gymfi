// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/ai/ai_tools.dart';
import 'package:gymfi_flutter/models/ai_config.dart';
import 'package:gymfi_flutter/services/ai_service.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/util/recipe_drafts.dart';
import 'package:gymfi_flutter/screens/ai_chat_screen.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/recipe.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A provider that logs four foods in one tool call, then answers in words.
class _FakeChatClient implements AiChatClient {
  int rounds = 0;

  @override
  Future<AiProviderReply> chatRound({
    required AiConfig config,
    required String system,
    required List<AiProviderTurn> turns,
    List<AiToolSpec>? tools,
    void Function(String chunk)? onText,
  }) async {
    if (rounds++ == 0) {
      return AiProviderReply(
        text: '',
        provider: 'gemini',
        calls: <AiToolCall>[
          AiToolCall(
            id: 'log-1',
            name: 'log_food',
            args: <String, dynamic>{
              'items': <Map<String, dynamic>>[
                <String, dynamic>{
                  'name': 'Egg',
                  'calories': 70,
                  'protein': 6,
                  'carbs': 1,
                  'fats': 5,
                  'amount': 2,
                  'amountType': 'piece',
                },
                <String, dynamic>{
                  'name': 'Toast',
                  'calories': 80,
                  'protein': 3,
                  'carbs': 14,
                  'fats': 1,
                },
                <String, dynamic>{
                  'name': 'Coffee',
                  'calories': 5,
                  'protein': 0,
                  'carbs': 1,
                  'fats': 0,
                },
                <String, dynamic>{
                  'name': 'Juice',
                  'calories': 40,
                  'protein': 0,
                  'carbs': 10,
                  'fats': 0,
                },
              ],
            },
          ),
        ],
      );
    }
    return const AiProviderReply(
      text: 'Logged all four items.',
      calls: <AiToolCall>[],
      provider: 'gemini',
    );
  }
}

Recipe _recipe() => Recipe(
  id: 'r1',
  name: 'Breakfast',
  ingredients: <RecipeIngredient>[
    RecipeIngredient(
      id: 'i1',
      name: 'Egg',
      amount: 2,
      calories: 140,
      protein: 12,
      carbs: 1,
      fats: 10,
      sodium: 140,
      amountType: 'piece',
    ),
    RecipeIngredient(
      id: 'i2',
      name: 'Toast',
      amount: 2,
      calories: 160,
      protein: 6,
      carbs: 30,
      fats: 2,
      sodium: 200,
      amountType: 'slice',
    ),
    RecipeIngredient(
      id: 'i3',
      name: 'Butter',
      amount: 10,
      calories: 72,
      protein: 0,
      carbs: 0,
      fats: 8,
      sodium: 2,
      amountType: 'grams',
    ),
  ],
  instructions: '',
  timestamp: 0,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('recipe drafts include every ingredient, scaled from the original', () {
    final List<FoodDraft> drafts = buildRecipeDrafts(_recipe(), <int, String>{
      0: '3',
      2: '20',
    });
    expect(drafts.map((FoodDraft d) => d.name), <String>[
      'Egg',
      'Toast',
      'Butter',
    ]);
    expect(drafts[0].amount, 3);
    expect(drafts[0].calories, 210);
    expect(drafts[1].calories, 160);
    expect(drafts[2].calories, 144);
  });

  testWidgets('one chat turn logs all four foods and persists them', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final AppState state = await AppState.bootstrap();
    state.saveSettings(state.settings.copyWith(name: 'Tester'));
    state.saveAiConfig(const AiConfig(geminiKey: 'test-key'));

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(home: AiChatScreen(client: _FakeChatClient())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('How can I help?'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField).first,
      'eggs, toast and coffee',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('ai-send')));
    await tester.pumpAndSettle();

    expect(state.logs, hasLength(4));
    expect(state.logs.map((FoodEntry e) => e.name), <String>[
      'Egg',
      'Toast',
      'Coffee',
      'Juice',
    ]);
    expect(find.text('Logged all four items.'), findsOneWidget);

    await state.persistNow();
    final AppState reloaded = await AppState.bootstrap();
    expect(reloaded.logs, hasLength(4));
    expect(reloaded.logs.map((FoodEntry e) => e.name), <String>[
      'Egg',
      'Toast',
      'Coffee',
      'Juice',
    ]);
    expect(reloaded.aiChats, hasLength(1));
    expect(reloaded.aiChats.first.messages, hasLength(2));
  });
}
