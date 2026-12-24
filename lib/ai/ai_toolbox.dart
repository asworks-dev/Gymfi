// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import '../models/ai_chat.dart';
import '../models/custom_food.dart';
import '../models/food_entry.dart';
import '../models/food_result.dart';
import '../models/json_helpers.dart';
import '../models/recipe.dart';
import '../models/user_settings.dart';
import '../services/barcode_service.dart';
import '../services/food_service.dart';
import '../services/web_search_service.dart';
import '../state/app_state.dart';
import '../util/dates.dart';
import '../util/training_stats.dart';

/// What one tool returns: a small result for the model, plus an optional panel
/// for the chat.
class AiToolResult {
  const AiToolResult(this.data, {this.artifact});

  final Map<String, dynamic> data;
  final AiArtifact? artifact;
}

/// Runs the assistant's tool calls against the live app state. Errors are
/// returned as `{error: ...}` so the model can explain them instead of the
/// whole chat failing.
class AiToolbox {
  AiToolbox({
    required this.state,
    required this.confirmVaultWrite,
    FoodService? food,
    BarcodeService? barcode,
    WebSearchService? web,
  }) : _food = food ?? FoodService(),
       _barcode = barcode ?? BarcodeService(),
       _web = web ?? WebSearchService();

  final AppState state;

  /// Every assistant write that changes saved data goes through the user:
  /// Vault items and settings today. The chat supplies a confirm sheet; a test
  /// can approve or refuse without the UI.
  final Future<bool> Function(String title, String message) confirmVaultWrite;
  final FoodService _food;
  final BarcodeService _barcode;
  final WebSearchService _web;

  Future<AiToolResult> run(String name, Map<String, dynamic> args) async {
    try {
      switch (name) {
        case 'web_search':
          return await _webSearch(args);
        case 'search_food_database':
          return await _search(args);
        case 'lookup_barcode':
          return await _barcodeLookup(args);
        case 'preview_food_log':
          return _previewFood(args);
        case 'log_food':
          return _logFood(args);
        case 'list_food_logs':
          return _listLogs(args);
        case 'update_food_log':
          return _updateLog(args);
        case 'delete_food_log':
          return _deleteLog(args);
        case 'daily_summary':
          return _summary(args);
        case 'list_vault':
          return _listVault();
        case 'add_vault_food':
          return await _addVault(args);
        case 'update_vault_food':
          return await _updateVault(args);
        case 'delete_vault_food':
          return await _deleteVault(args);
        case 'list_recipes':
          return _listRecipes();
        case 'create_recipe':
          return _createRecipe(args);
        case 'update_recipe':
          return _updateRecipe(args);
        case 'delete_recipe':
          return _deleteRecipe(args);
        case 'log_recipe':
          return _logRecipe(args);
        case 'profile_overview':
          return _profile();
        case 'update_settings':
          return await _updateSettings(args);
        default:
          return AiToolResult(<String, dynamic>{
            'error': 'Unknown tool: $name',
          });
      }
    } catch (error) {
      return AiToolResult(<String, dynamic>{'error': '$error'});
    }
  }

  // ---------------------------------------------------------------------------
  // Web search
  // ---------------------------------------------------------------------------

  Future<AiToolResult> _webSearch(Map<String, dynamic> args) async {
    final String query = _s(args, 'query');
    if (query.isEmpty) {
      return AiToolResult(<String, dynamic>{
        'error': 'A web search query is needed.',
      });
    }
    final WebSearchResponse response = await _web.search(query);
    if (!response.ok) {
      return AiToolResult(<String, dynamic>{
        'query': query,
        'error': response.error,
        'note':
            'Answer from your own knowledge and say that web search failed.',
      });
    }
    return AiToolResult(<String, dynamic>{
      'query': query,
      'count': response.hits.length,
      'results': response.hits
          .map((WebSearchHit hit) => hit.toJson())
          .toList(growable: false),
      if (response.hits.isEmpty)
        'note': 'No public result. Say that you could not find a source.',
    });
  }

  // ---------------------------------------------------------------------------
  // Food databases and barcode
  // ---------------------------------------------------------------------------

  Future<AiToolResult> _search(Map<String, dynamic> args) async {
    final String query = _s(args, 'query');
    if (query.isEmpty) {
      return AiToolResult(<String, dynamic>{
        'error': 'A search query is needed.',
      });
    }
    final String needle = query.toLowerCase();
    final FoodSearchReport report = await _food.searchAll(query);
    final List<Map<String, dynamic>> items = report.results
        .take(8)
        .map(_foodJson)
        .toList(growable: false);
    final List<Map<String, dynamic>> vaultMatches = state.customFoods
        .where((CustomFood food) => food.name.toLowerCase().contains(needle))
        .take(5)
        .map(_vaultJson)
        .toList(growable: false);
    final List<Map<String, dynamic>> recipeMatches = state.recipes
        .where(
          (Recipe recipe) =>
              recipe.name.toLowerCase().contains(needle) ||
              recipe.ingredients.any(
                (RecipeIngredient item) =>
                    item.name.toLowerCase().contains(needle),
              ),
        )
        .take(5)
        .map(_recipeJson)
        .toList(growable: false);
    final List<Map<String, dynamic>> today = <Map<String, dynamic>>[
      for (final FoodEntry entry in state.todayLogs.take(24))
        <String, dynamic>{
          'id': entry.id,
          'name': entry.name,
          'amount': _round(entry.amount),
          'amountType': entry.amountType,
          'calories': _round(entry.calories),
          'protein': _round(entry.protein),
          'carbs': _round(entry.carbs),
          'fats': _round(entry.fats),
        },
    ];
    final bool foundAnything =
        items.isNotEmpty || vaultMatches.isNotEmpty || recipeMatches.isNotEmpty;
    final Map<String, dynamic> data = <String, dynamic>{
      'query': query,
      'count': items.length,
      'items': items,
      'vault_matches': vaultMatches,
      'recipe_matches': recipeMatches,
      'today_recent': today,
      'today_totals': _totals(state.todayTotals),
      if (!foundAnything)
        'note': 'No local or database match. Estimate and say so.',
    };
    return AiToolResult(
      data,
      artifact: AiArtifact(kind: 'foods', title: 'Food search', data: data),
    );
  }

  Future<AiToolResult> _barcodeLookup(Map<String, dynamic> args) async {
    final String code = _s(args, 'barcode');
    if (code.isEmpty) {
      return AiToolResult(<String, dynamic>{'error': 'A barcode is needed.'});
    }
    final BarcodeLookup? found = await _barcode.lookup(code);
    if (found == null) {
      return AiToolResult(<String, dynamic>{
        'barcode': code,
        'error': 'No database has that barcode. Ask for the label or estimate.',
      });
    }
    final Map<String, dynamic> item = _foodJson(found.food);
    final Map<String, dynamic> data = <String, dynamic>{
      'barcode': code,
      'source': found.source,
      'item': item,
    };
    return AiToolResult(
      data,
      artifact: AiArtifact(kind: 'barcode', title: 'Barcode scan', data: data),
    );
  }

  Map<String, dynamic> _foodJson(FoodResult food) => <String, dynamic>{
    'name': food.name,
    'per_100g': <String, dynamic>{
      'calories': _round(food.caloriesPer100g),
      'protein': _round(food.proteinPer100g),
      'carbs': _round(food.carbsPer100g),
      'fats': _round(food.fatsPer100g),
      'sodium': _round(food.sodiumPer100g),
    },
    'measures': <Map<String, dynamic>>[
      for (final FoodMeasure measure in food.measures.take(4))
        <String, dynamic>{
          'label': measure.label,
          'grams': _round(measure.gramWeight),
        },
    ],
    'source': food.sourceLabel,
  };

  // ---------------------------------------------------------------------------
  // Diary
  // ---------------------------------------------------------------------------

  List<FoodDraft> _draftsFrom(Map<String, dynamic> args) {
    final List<FoodDraft> drafts = <FoodDraft>[];
    for (final Map<String, dynamic> row in _rows(args['items'])) {
      final String name = _s(row, 'name');
      if (name.isEmpty) continue;
      drafts.add(
        FoodDraft(
          name: name,
          amount: _d(row, 'amount', 1),
          amountType: _s(row, 'amountType', 'serving'),
          calories: _d(row, 'calories'),
          protein: _d(row, 'protein'),
          carbs: _d(row, 'carbs'),
          fats: _d(row, 'fats'),
          sodium: _d(row, 'sodium'),
        ),
      );
    }
    return drafts;
  }

  List<Map<String, dynamic>> _draftJson(List<FoodDraft> drafts) =>
      <Map<String, dynamic>>[
        for (final FoodDraft draft in drafts)
          <String, dynamic>{
            'name': draft.name,
            'amount': _round(draft.amount),
            'amountType': draft.amountType,
            'calories': _round(draft.calories),
            'protein': _round(draft.protein),
            'carbs': _round(draft.carbs),
            'fats': _round(draft.fats),
            'sodium': _round(draft.sodium),
          },
      ];

  AiToolResult _previewFood(Map<String, dynamic> args) {
    final List<FoodDraft> drafts = _draftsFrom(args);
    if (drafts.isEmpty) {
      return AiToolResult(<String, dynamic>{
        'error': 'No food items to preview.',
      });
    }
    final Map<String, dynamic> data = <String, dynamic>{
      'ready': true,
      'logged': false,
      'count': drafts.length,
      'items': _draftJson(drafts),
      'today_totals': _totals(state.todayTotals),
    };
    return AiToolResult(
      data,
      artifact: AiArtifact(kind: 'proposed', title: 'Ready to log', data: data),
    );
  }

  AiToolResult _logFood(Map<String, dynamic> args) {
    final List<FoodDraft> drafts = _draftsFrom(args);
    if (drafts.isEmpty) {
      return AiToolResult(<String, dynamic>{'error': 'No food items to log.'});
    }
    final List<FoodEntry> created = state.addLogs(drafts);
    final Map<String, dynamic> totals = _totals(state.todayTotals);
    final Map<String, dynamic> data = <String, dynamic>{
      'logged': created.length,
      'items': <Map<String, dynamic>>[
        for (final FoodEntry entry in created) _entryJson(entry),
      ],
      'ids': <String>[for (final FoodEntry entry in created) entry.id],
      'today_totals': totals,
    };
    return AiToolResult(
      data,
      artifact: AiArtifact(kind: 'logged', title: 'Diary updated', data: data),
    );
  }

  AiToolResult _listLogs(Map<String, dynamic> args) {
    final String day = _day(args);
    final List<FoodEntry> entries = state.entriesForDateKey(day);
    final Map<String, dynamic> data = <String, dynamic>{
      'date': day,
      'items': <Map<String, dynamic>>[
        for (final FoodEntry entry in entries) _entryJson(entry),
      ],
      'totals': _totals(MacroTotals.of(entries)),
    };
    return AiToolResult(
      data,
      artifact: AiArtifact(kind: 'logs', title: 'Diary · $day', data: data),
    );
  }

  AiToolResult _updateLog(Map<String, dynamic> args) {
    final String id = _s(args, 'id');
    FoodEntry? found;
    for (final FoodEntry entry in state.logs) {
      if (entry.id == id) found = entry;
    }
    if (found == null) {
      return AiToolResult(<String, dynamic>{
        'error': 'No diary entry with id $id.',
      });
    }
    final FoodEntry updated = found.copyWith(
      name: args.containsKey('name') ? _s(args, 'name') : null,
      amount: args.containsKey('amount') ? _d(args, 'amount') : null,
      amountType: args.containsKey('amountType')
          ? _s(args, 'amountType')
          : null,
      calories: args.containsKey('calories') ? _d(args, 'calories') : null,
      protein: args.containsKey('protein') ? _d(args, 'protein') : null,
      carbs: args.containsKey('carbs') ? _d(args, 'carbs') : null,
      fats: args.containsKey('fats') ? _d(args, 'fats') : null,
      sodium: args.containsKey('sodium') ? _d(args, 'sodium') : null,
    );
    state.updateLog(updated);
    return AiToolResult(<String, dynamic>{
      'updated': updated.name,
      'calories': _round(updated.calories),
      'protein': _round(updated.protein),
    });
  }

  AiToolResult _deleteLog(Map<String, dynamic> args) {
    final String id = _s(args, 'id');
    FoodEntry? found;
    for (final FoodEntry entry in state.logs) {
      if (entry.id == id) found = entry;
    }
    if (found == null) {
      return AiToolResult(<String, dynamic>{
        'error': 'No diary entry with id $id.',
      });
    }
    state.deleteLog(id);
    return AiToolResult(<String, dynamic>{'deleted': found.name});
  }

  AiToolResult _summary(Map<String, dynamic> args) {
    final String day = _day(args);
    final MacroTotals totals = MacroTotals.of(state.entriesForDateKey(day));
    final Map<String, dynamic> map = _totals(totals);
    final Map<String, dynamic> targets = <String, dynamic>{
      'calories': state.settings.dailyCalories,
      'protein': state.settings.dailyProtein,
    };
    final Map<String, dynamic> data = <String, dynamic>{
      'date': day,
      'totals': map,
      'targets': targets,
      'left': <String, dynamic>{
        'calories': _round(state.settings.dailyCalories - totals.calories),
        'protein': _round(state.settings.dailyProtein - totals.protein),
      },
      'entries': state.entriesForDateKey(day).length,
    };
    return AiToolResult(
      data,
      artifact: AiArtifact(kind: 'summary', title: 'Day summary', data: data),
    );
  }

  Map<String, dynamic> _totals(MacroTotals totals) => <String, dynamic>{
    'calories': _round(totals.calories),
    'protein': _round(totals.protein),
    'carbs': _round(totals.carbs),
    'fats': _round(totals.fats),
    'sodium': _round(totals.sodium),
  };

  // ---------------------------------------------------------------------------
  // Vault
  // ---------------------------------------------------------------------------

  AiToolResult _listVault() {
    final List<CustomFood> shown = state.customFoods
        .take(24)
        .toList(growable: false);
    final Map<String, dynamic> data = <String, dynamic>{
      'count': state.customFoods.length,
      'returned': shown.length,
      if (state.customFoods.length > shown.length)
        'note': 'Showing the first 24 Vault foods.',
      'items': <Map<String, dynamic>>[
        for (final CustomFood food in shown) _vaultJson(food),
      ],
    };
    return AiToolResult(
      data,
      artifact: AiArtifact(kind: 'vault', title: 'Your Vault', data: data),
    );
  }

  Future<AiToolResult> _addVault(Map<String, dynamic> args) async {
    final String name = _s(args, 'name');
    if (name.isEmpty) {
      return AiToolResult(<String, dynamic>{'error': 'A food name is needed.'});
    }
    final String unit = _s(args, 'serving_unit');
    final CustomFood food = CustomFood(
      id: state.uuid.v4(),
      name: name,
      calories: _d(args, 'calories'),
      protein: _d(args, 'protein'),
      carbs: _d(args, 'carbs'),
      fats: _d(args, 'fats'),
      sodium: _d(args, 'sodium'),
      servingSizeGrams: _d(args, 'serving_grams', 100),
      servingUnitName: unit.isEmpty ? null : unit,
    );
    final bool allowed = await confirmVaultWrite(
      'Save to Vault?',
      'The assistant wants to save ${food.name} '
          '(${food.calories.round()} kcal, ${food.protein.round()} g protein) '
          'to your Vault. Nothing is saved unless you approve.',
    );
    if (!allowed) {
      return AiToolResult(<String, dynamic>{'saved': false, 'cancelled': true});
    }
    state.addCustomFood(food);
    final Map<String, dynamic> item = _vaultJson(food);
    final Map<String, dynamic> data = <String, dynamic>{
      'saved': true,
      'item': item,
    };
    return AiToolResult(
      data,
      artifact: AiArtifact(
        kind: 'vault_item',
        title: 'Saved to Vault',
        data: data,
      ),
    );
  }

  Future<AiToolResult> _updateVault(Map<String, dynamic> args) async {
    final String id = _s(args, 'id');
    CustomFood? found;
    for (final CustomFood food in state.customFoods) {
      if (food.id == id) found = food;
    }
    if (found == null) {
      return AiToolResult(<String, dynamic>{
        'error': 'No Vault food with id $id.',
      });
    }
    final String unit = args.containsKey('serving_unit')
        ? _s(args, 'serving_unit')
        : (found.servingUnitName ?? '');
    final CustomFood updated = CustomFood(
      id: found.id,
      name: args.containsKey('name') ? _s(args, 'name') : found.name,
      calories: args.containsKey('calories')
          ? _d(args, 'calories')
          : found.calories,
      protein: args.containsKey('protein')
          ? _d(args, 'protein')
          : found.protein,
      carbs: args.containsKey('carbs') ? _d(args, 'carbs') : found.carbs,
      fats: args.containsKey('fats') ? _d(args, 'fats') : found.fats,
      sodium: args.containsKey('sodium') ? _d(args, 'sodium') : found.sodium,
      servingSizeGrams: args.containsKey('serving_grams')
          ? _d(args, 'serving_grams', found.servingSizeGrams)
          : found.servingSizeGrams,
      servingUnitName: unit.trim().isEmpty ? null : unit.trim(),
    );
    final bool allowed = await confirmVaultWrite(
      'Change this Vault food?',
      'The assistant wants to change ${found.name} to ${updated.name} '
          '(${updated.calories.round()} kcal, ${updated.protein.round()} g '
          'protein). Nothing changes unless you approve.',
    );
    if (!allowed) {
      return AiToolResult(<String, dynamic>{
        'updated': false,
        'cancelled': true,
      });
    }
    state.updateCustomFood(updated);
    return AiToolResult(<String, dynamic>{
      'updated': updated.name,
      'item': _vaultJson(updated),
    });
  }

  Future<AiToolResult> _deleteVault(Map<String, dynamic> args) async {
    final String id = _s(args, 'id');
    CustomFood? found;
    for (final CustomFood food in state.customFoods) {
      if (food.id == id) found = food;
    }
    if (found == null) {
      return AiToolResult(<String, dynamic>{
        'error': 'No Vault food with id $id.',
      });
    }
    final bool allowed = await confirmVaultWrite(
      'Delete this Vault food?',
      'The assistant wants to delete ${found.name} from your Vault. '
          'The food is kept unless you approve.',
    );
    if (!allowed) {
      return AiToolResult(<String, dynamic>{
        'deleted': false,
        'cancelled': true,
      });
    }
    state.deleteCustomFood(id);
    return AiToolResult(<String, dynamic>{'deleted': found.name});
  }

  Map<String, dynamic> _vaultJson(CustomFood food) => <String, dynamic>{
    'id': food.id,
    'name': food.name,
    'serving_grams': _round(food.servingSizeGrams),
    'serving_unit': food.unitName,
    'calories': _round(food.calories),
    'protein': _round(food.protein),
    'carbs': _round(food.carbs),
    'fats': _round(food.fats),
    'sodium': _round(food.sodium),
  };

  // ---------------------------------------------------------------------------
  // Flavor Vault
  // ---------------------------------------------------------------------------

  AiToolResult _listRecipes() {
    final List<Recipe> shown = state.recipes.take(16).toList(growable: false);
    final Map<String, dynamic> data = <String, dynamic>{
      'count': state.recipes.length,
      'returned': shown.length,
      if (state.recipes.length > shown.length)
        'note': 'Showing the first 16 recipes.',
      'items': <Map<String, dynamic>>[
        for (final Recipe recipe in shown) _recipeJson(recipe),
      ],
    };
    return AiToolResult(
      data,
      artifact: AiArtifact(kind: 'recipes', title: 'Flavor Vault', data: data),
    );
  }

  AiToolResult _createRecipe(Map<String, dynamic> args) {
    final String name = _s(args, 'name');
    final List<RecipeIngredient> ingredients = <RecipeIngredient>[];
    for (final Map<String, dynamic> row in _rows(args['ingredients'])) {
      final String itemName = _s(row, 'name');
      if (itemName.isEmpty) continue;
      ingredients.add(
        RecipeIngredient(
          id: state.uuid.v4(),
          name: itemName,
          amount: _d(row, 'amount', 1),
          amountType: _s(row, 'amountType', 'serving'),
          calories: _d(row, 'calories'),
          protein: _d(row, 'protein'),
          carbs: _d(row, 'carbs'),
          fats: _d(row, 'fats'),
          sodium: _d(row, 'sodium'),
        ),
      );
    }
    if (name.isEmpty || ingredients.isEmpty) {
      return AiToolResult(<String, dynamic>{
        'error': 'A recipe needs a name and at least one ingredient.',
      });
    }
    final Recipe recipe = Recipe(
      id: state.uuid.v4(),
      name: name,
      ingredients: ingredients,
      instructions: _s(args, 'instructions'),
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
    state.addRecipe(recipe);
    final Map<String, dynamic> data = <String, dynamic>{
      'saved': true,
      ..._recipeJson(recipe),
    };
    return AiToolResult(
      data,
      artifact: AiArtifact(kind: 'recipe', title: 'Saved recipe', data: data),
    );
  }

  AiToolResult _updateRecipe(Map<String, dynamic> args) {
    final String id = _s(args, 'id');
    Recipe? found;
    for (final Recipe recipe in state.recipes) {
      if (recipe.id == id) found = recipe;
    }
    if (found == null) {
      return AiToolResult(<String, dynamic>{'error': 'No recipe with id $id.'});
    }
    List<RecipeIngredient> ingredients = found.ingredients;
    if (args.containsKey('ingredients')) {
      final List<RecipeIngredient> next = <RecipeIngredient>[];
      for (final Map<String, dynamic> row in _rows(args['ingredients'])) {
        final String itemName = _s(row, 'name');
        if (itemName.isEmpty) continue;
        next.add(
          RecipeIngredient(
            id: state.uuid.v4(),
            name: itemName,
            amount: _d(row, 'amount', 1),
            amountType: _s(row, 'amountType', 'serving'),
            calories: _d(row, 'calories'),
            protein: _d(row, 'protein'),
            carbs: _d(row, 'carbs'),
            fats: _d(row, 'fats'),
            sodium: _d(row, 'sodium'),
          ),
        );
      }
      if (next.isEmpty) {
        return AiToolResult(<String, dynamic>{
          'error': 'The new ingredient list is empty. Nothing changed.',
        });
      }
      ingredients = next;
    }
    final Recipe updated = Recipe(
      id: found.id,
      name: args.containsKey('name') ? _s(args, 'name') : found.name,
      ingredients: ingredients,
      instructions: args.containsKey('instructions')
          ? _s(args, 'instructions')
          : found.instructions,
      timestamp: found.timestamp,
    );
    state.updateRecipe(updated);
    return AiToolResult(<String, dynamic>{
      'updated': updated.name,
      'recipe': _recipeJson(updated),
    });
  }

  AiToolResult _deleteRecipe(Map<String, dynamic> args) {
    final String id = _s(args, 'id');
    Recipe? found;
    for (final Recipe recipe in state.recipes) {
      if (recipe.id == id) found = recipe;
    }
    if (found == null) {
      return AiToolResult(<String, dynamic>{'error': 'No recipe with id $id.'});
    }
    state.deleteRecipe(id);
    return AiToolResult(<String, dynamic>{'deleted': found.name});
  }

  AiToolResult _logRecipe(Map<String, dynamic> args) {
    final String id = _s(args, 'id');
    Recipe? found;
    for (final Recipe recipe in state.recipes) {
      if (recipe.id == id) found = recipe;
    }
    if (found == null) {
      return AiToolResult(<String, dynamic>{'error': 'No recipe with id $id.'});
    }
    final double servings = _d(args, 'servings', 1);
    if (!servings.isFinite || servings <= 0) {
      return AiToolResult(<String, dynamic>{
        'error': 'Servings must be a positive number.',
      });
    }
    final List<FoodDraft> drafts = <FoodDraft>[
      for (final RecipeIngredient ingredient in found.ingredients)
        FoodDraft(
          name: ingredient.name,
          amount: ingredient.amount * servings,
          amountType: ingredient.amountType,
          calories: ingredient.calories * servings,
          protein: ingredient.protein * servings,
          carbs: ingredient.carbs * servings,
          fats: ingredient.fats * servings,
          sodium: ingredient.sodium * servings,
        ),
    ];
    final List<FoodEntry> created = state.addLogs(drafts);
    final Map<String, dynamic> data = <String, dynamic>{
      'logged': created.length,
      'items': <Map<String, dynamic>>[
        for (final FoodEntry entry in created) _entryJson(entry),
      ],
      'ids': <String>[for (final FoodEntry entry in created) entry.id],
      'recipe': found.name,
      'servings': servings,
      'today_totals': _totals(state.todayTotals),
    };
    return AiToolResult(
      data,
      artifact: AiArtifact(kind: 'logged', title: 'Recipe logged', data: data),
    );
  }

  Map<String, dynamic> _recipeJson(Recipe recipe) => <String, dynamic>{
    'id': recipe.id,
    'name': recipe.name,
    'calories': _round(recipe.calories),
    'protein': _round(
      recipe.ingredients.fold<double>(
        0,
        (double sum, RecipeIngredient ingredient) => sum + ingredient.protein,
      ),
    ),
    'ingredients': <Map<String, dynamic>>[
      for (final RecipeIngredient ingredient in recipe.ingredients)
        <String, dynamic>{
          'name': ingredient.name,
          'amount': _round(ingredient.amount),
          'amountType': ingredient.amountType,
          'calories': _round(ingredient.calories),
        },
    ],
    'instructions': recipe.instructions,
  };

  // ---------------------------------------------------------------------------
  // Profile and training
  // ---------------------------------------------------------------------------

  AiToolResult _profile() {
    final DateTime now = DateTime.now();
    final DateTime from = startOfDay(now.subtract(const Duration(days: 6)));
    final double weight = state.latestWeightKg ?? state.settings.weightKg;
    final int sessions = state.workoutLogs
        .where((log) => !parseDateKey(log.date).isBefore(from))
        .length;
    final Map<String, dynamic> data = <String, dynamic>{
      'name': state.settings.name,
      'goal': state.settings.goal,
      'unit': state.settings.unit,
      'unit_system': state.settings.unitSystem,
      'daily_targets': <String, dynamic>{
        'calories': state.settings.dailyCalories,
        'protein': state.settings.dailyProtein,
      },
      'weight_kg': _round(weight),
      'height_cm': state.settings.heightCm,
      'age': state.settings.age,
      'streak_days': streakDays(state.workoutLogs, state.dayMarks, now),
      'sessions_7d': sessions,
      'sets_7d': setsBetween(state.workoutLogs, from, now),
      'volume_7d_kg': volumeKgBetween(state.workoutLogs, from, now).round(),
      'recipes': state.recipes.length,
      'vault_foods': state.customFoods.length,
      'diary_entries_today': state.todayLogs.length,
    };
    return AiToolResult(
      data,
      artifact: AiArtifact(kind: 'profile', title: 'Your week', data: data),
    );
  }

  Future<AiToolResult> _updateSettings(Map<String, dynamic> args) async {
    final UserSettings before = state.settings;
    final bool hasName = args.containsKey('name');
    final bool hasCalories = args.containsKey('daily_calories');
    final bool hasProtein = args.containsKey('daily_protein');
    final bool hasUnit = args.containsKey('unit_system');
    if (!hasName && !hasCalories && !hasProtein && !hasUnit) {
      return AiToolResult(<String, dynamic>{
        'error':
            'No setting to change. Send a name, calorie target, protein '
            'target or unit.',
      });
    }

    final String name = hasName ? _s(args, 'name') : before.name;
    if (hasName && name.isEmpty) {
      return AiToolResult(<String, dynamic>{
        'error': 'The name cannot be empty.',
      });
    }
    final double calories = hasCalories
        ? _d(args, 'daily_calories', before.dailyCalories.toDouble())
        : before.dailyCalories.toDouble();
    final double protein = hasProtein
        ? _d(args, 'daily_protein', before.dailyProtein.toDouble())
        : before.dailyProtein.toDouble();
    final String unit = hasUnit
        ? _s(args, 'unit_system', before.unitSystem).toLowerCase()
        : before.unitSystem;
    if (!calories.isFinite || calories < 800 || calories > 10000) {
      return AiToolResult(<String, dynamic>{
        'error': 'The calorie target must be between 800 and 10000.',
      });
    }
    if (!protein.isFinite || protein < 20 || protein > 500) {
      return AiToolResult(<String, dynamic>{
        'error': 'The protein target must be between 20 and 500 grams.',
      });
    }
    if (unit != 'kg' && unit != 'lb') {
      return AiToolResult(<String, dynamic>{
        'error': 'The unit must be kg or lb.',
      });
    }

    final List<String> changes = <String>[
      if (hasName) 'name to ${name.trim()}',
      if (hasCalories) 'calories to ${calories.round()} kcal',
      if (hasProtein) 'protein to ${protein.round()} g',
      if (hasUnit) 'units to $unit',
    ];
    final bool allowed = await confirmVaultWrite(
      'Change these settings?',
      'The assistant wants to change your ${changes.join(', ')}. '
          'Nothing changes unless you approve.',
    );
    if (!allowed) {
      return AiToolResult(<String, dynamic>{
        'updated': false,
        'cancelled': true,
      });
    }

    final UserSettings updated = before.copyWith(
      name: name.trim(),
      dailyCalories: calories.round(),
      dailyProtein: protein.round(),
      unitSystem: unit,
    );
    state.saveSettings(updated);
    return AiToolResult(<String, dynamic>{
      'updated': true,
      'name': updated.name,
      'daily_calories': updated.dailyCalories,
      'daily_protein': updated.dailyProtein,
      'unit_system': updated.unitSystem,
      'unit': updated.unit,
    });
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  Map<String, dynamic> _entryJson(FoodEntry entry) => <String, dynamic>{
    'id': entry.id,
    'name': entry.name,
    'amount': _round(entry.amount),
    'amountType': entry.amountType,
    'calories': _round(entry.calories),
    'protein': _round(entry.protein),
    'carbs': _round(entry.carbs),
    'fats': _round(entry.fats),
    'sodium': _round(entry.sodium),
    'time': entry.dateTime.toIso8601String(),
  };

  String _s(Map<String, dynamic> args, String key, [String fallback = '']) {
    final Object? value = args[key];
    if (value == null) return fallback;
    return value.toString().trim();
  }

  double _d(Map<String, dynamic> args, String key, [double fallback = 0]) {
    final Object? value = args[key];
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim()) ?? fallback;
    return fallback;
  }

  List<Map<String, dynamic>> _rows(Object? value) => jMapList(value);

  String _day(Map<String, dynamic> args) {
    final String raw = _s(args, 'date');
    if (raw.isEmpty) return dateKeyOf(DateTime.now());
    final DateTime? parsed = DateTime.tryParse(raw);
    return dateKeyOf(parsed ?? DateTime.now());
  }

  double _round(double value) => (value * 10).round() / 10;
}
