// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/ai/ai_toolbox.dart';
import 'package:gymfi_flutter/models/custom_food.dart';
import 'package:gymfi_flutter/services/key_vault.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppState state = await AppState.bootstrap(vault: MemoryKeyVault());
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a refused Vault save changes nothing', () async {
    final AppState state = await _state();
    int asks = 0;
    final AiToolbox toolbox = AiToolbox(
      state: state,
      confirmVaultWrite: (String title, String message) async {
        asks++;
        expect(title, 'Save to Vault?');
        expect(message, contains('Nothing is saved'));
        return false;
      },
    );

    final AiToolResult result = await toolbox.run(
      'add_vault_food',
      <String, dynamic>{
        'name': 'My shake',
        'calories': 200,
        'protein': 30,
      },
    );

    expect(asks, 1);
    expect(state.customFoods, isEmpty);
    expect(result.data['saved'], isFalse);
    expect(result.data['cancelled'], isTrue);
  });

  test('an approved Vault save writes the food', () async {
    final AppState state = await _state();
    final AiToolbox toolbox = AiToolbox(
      state: state,
      confirmVaultWrite: (_, _) async => true,
    );

    final AiToolResult result = await toolbox.run(
      'add_vault_food',
      <String, dynamic>{
        'name': 'My shake',
        'calories': 200,
        'protein': 30,
      },
    );

    expect(state.customFoods.single.name, 'My shake');
    expect(result.data['saved'], isTrue);
  });

  test('a refused update and delete keep the Vault food', () async {
    final AppState state = await _state();
    final CustomFood food = CustomFood(
      id: 'v1',
      name: 'Rice',
      calories: 130,
      protein: 3,
      carbs: 28,
      fats: 0.3,
      sodium: 1,
      servingSizeGrams: 100,
    );
    state.addCustomFood(food);
    final AiToolbox toolbox = AiToolbox(
      state: state,
      confirmVaultWrite: (_, _) async => false,
    );

    final AiToolResult update = await toolbox.run(
      'update_vault_food',
      <String, dynamic>{'id': 'v1', 'protein': 9},
    );
    expect(update.data['cancelled'], isTrue);
    expect(state.customFoods.single.protein, 3);

    final AiToolResult delete = await toolbox.run(
      'delete_vault_food',
      <String, dynamic>{'id': 'v1'},
    );
    expect(delete.data['cancelled'], isTrue);
    expect(state.customFoods.single.name, 'Rice');
  });

  test('logging a meal never writes to the Vault', () async {
    final AppState state = await _state();
    int asks = 0;
    final AiToolbox toolbox = AiToolbox(
      state: state,
      confirmVaultWrite: (_, _) async {
        asks++;
        return true;
      },
    );

    await toolbox.run('log_food', <String, dynamic>{
      'items': <Map<String, dynamic>>[
        <String, dynamic>{
          'name': 'Egg',
          'calories': 70,
          'protein': 6,
          'amount': 1,
          'amountType': 'piece',
        },
      ],
    });

    expect(state.logs, hasLength(1));
    expect(state.customFoods, isEmpty);
    expect(asks, 0);
  });
}
