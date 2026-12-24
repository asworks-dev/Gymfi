// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/custom_food.dart';
import '../models/food_entry.dart';
import '../models/food_result.dart';
import '../models/recipe.dart';
import '../services/food_service.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/recipe_drafts.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import 'custom_db_sheet.dart';

/// A search hit as a reusable vault food. Nutrients stay per 100 g; the
/// chosen portion becomes the serving size, so "1 cup" or "250 g" survives.
CustomFood customFoodFromResult(
  FoodResult food, {
  required String id,
  FoodMeasure? measure,
  double quantity = 100,
}) {
  double servingGrams = 100;
  String servingName = '100g';
  if (measure != null) {
    servingGrams = measure.gramWeight;
    servingName = measure.label;
  } else if (quantity.isFinite && quantity > 0 && quantity != 100) {
    servingGrams = quantity;
    servingName = '${quantity.round()}g';
  }
  return CustomFood(
    id: id,
    name: food.name,
    calories: food.caloriesPer100g,
    protein: food.proteinPer100g,
    carbs: food.carbsPer100g,
    fats: food.fatsPer100g,
    sodium: food.sodiumPer100g,
    servingSizeGrams: servingGrams,
    servingUnitName: servingName,
  );
}

/// Folds accents so `ric` finds `Arroz`/`Riz`/`Río` style names typed
/// without the accent. It is local-only; the database query is unchanged.
String _fold(String value) {
  const Map<String, String> accents = <String, String>{
    'à': 'a',
    'á': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'å': 'a',
    'æ': 'ae',
    'ç': 'c',
    'è': 'e',
    'é': 'e',
    'ê': 'e',
    'ë': 'e',
    'ì': 'i',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'ñ': 'n',
    'ò': 'o',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ø': 'o',
    'œ': 'oe',
    'ß': 'ss',
    'ù': 'u',
    'ú': 'u',
    'û': 'u',
    'ü': 'u',
    'ý': 'y',
    'ÿ': 'y',
    'ł': 'l',
    'đ': 'd',
  };
  final String lower = value.toLowerCase();
  final StringBuffer out = StringBuffer();
  for (final int rune in lower.runes) {
    final String char = String.fromCharCode(rune);
    out.write(accents[char] ?? char);
  }
  return out.toString();
}

class SearchSheet extends StatefulWidget {
  const SearchSheet({
    super.key,
    this.onPicked,
    this.initialQuery,
    this.foodService,
    this.title = 'Log Fuel',
    this.subtitle = 'Your Vault, recipes and food databases',
    this.pickLabel = 'Log Fuel',
  });

  /// When provided (recipe editor / swap food), the picked draft is returned
  /// instead of being logged straight away.
  final ValueChanged<FoodDraft>? onPicked;
  final String? initialQuery;
  final String title;
  final String subtitle;

  /// The submit label when a pick does not log the food.
  final String pickLabel;

  /// Injected by tests; the app uses the live service.
  final FoodService? foodService;

  @override
  State<SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<SearchSheet> {
  late final FoodService _food = widget.foodService ?? FoodService();
  final TextEditingController _query = TextEditingController();
  final TextEditingController _amount = TextEditingController(text: '100');

  Timer? _debounce;
  StreamSubscription<FoodSearchReport>? _searchSub;
  int _requestId = 0;
  bool _searching = false;
  FoodSearchReport? _report;
  FoodResult? _selected;
  Recipe? _selectedRecipe;
  String _amountType = 'grams';
  List<CustomFood> _vaultMatches = <CustomFood>[];
  List<Recipe> _recipeMatches = <Recipe>[];

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null && widget.initialQuery!.trim().isNotEmpty) {
      _query.text = widget.initialQuery!;
      final String first = widget.initialQuery!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onQueryChanged(first);
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchSub?.cancel();
    _query.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _requestId++;
    _searchSub?.cancel();
    final AppState state = AppScope.read(context);
    final String trimmed = value.trim();
    final String needle = _fold(trimmed);
    setState(() {
      _selected = null;
      _selectedRecipe = null;
      _vaultMatches = trimmed.isEmpty
          ? <CustomFood>[]
          : state.customFoods
                .where((CustomFood food) => _fold(food.name).contains(needle))
                .toList(growable: false);
      _recipeMatches = trimmed.isEmpty
          ? <Recipe>[]
          : state.recipes
                .where(
                  (Recipe recipe) =>
                      _fold(recipe.name).contains(needle) ||
                      recipe.ingredients.any(
                        (RecipeIngredient item) =>
                            _fold(item.name).contains(needle),
                      ),
                )
                .toList(growable: false);
      _report = null;
      _searching = false;
    });
    _debounce?.cancel();
    if (trimmed.length <= 1) return;
    _debounce = Timer(
      const Duration(milliseconds: 400),
      () => _runSearch(trimmed),
    );
  }

  void _runSearch(String value) {
    if (!mounted) return;
    final int request = ++_requestId;
    if (value.trim().length <= 1) {
      setState(() {
        _report = null;
        _searching = false;
      });
      return;
    }
    _searchSub?.cancel();
    setState(() {
      _searching = true;
      _report = null;
    });
    _searchSub = _food
        .searchStream(value)
        .listen(
          (FoodSearchReport report) {
            if (!mounted || request != _requestId) return;
            setState(() {
              _report = report;
              _searching = !report.isComplete;
            });
          },
          onError: (Object _) {
            if (!mounted || request != _requestId) return;
            setState(() => _searching = false);
          },
        );
  }

  void _selectRecipe(Recipe recipe) {
    setState(() {
      _selectedRecipe = recipe;
      _selected = null;
    });
  }

  void _logRecipe(Recipe recipe) {
    final List<FoodDraft> drafts = buildRecipeDrafts(
      recipe,
      const <int, String>{},
    );
    if (drafts.isEmpty) {
      showToast(context, 'This recipe has no ingredients');
      return;
    }
    AppScope.read(context).addLogs(drafts);
    showToast(
      context,
      '${drafts.length} item${drafts.length == 1 ? '' : 's'} logged',
    );
    Navigator.of(context).pop();
  }

  void _selectResult(FoodResult food) {
    // Open on the portion people normally log: one egg, one tablespoon,
    // one cup or the database serving. 100 g stays available as a chip.
    final FoodMeasure portion = food.primaryMeasure;
    setState(() {
      _selected = food;
      _selectedRecipe = null;
      _amountType = portion.label;
      _amount.text = '1';
    });
  }

  void _selectCustom(CustomFood food) {
    final String unit = food.unitName;
    setState(() {
      _selected = FoodResult(
        name: food.name,
        caloriesPer100g: food.per100(food.calories),
        proteinPer100g: food.per100(food.protein),
        carbsPer100g: food.per100(food.carbs),
        fatsPer100g: food.per100(food.fats),
        sodiumPer100g: food.per100(food.sodium),
        measures: <FoodMeasure>[
          const FoodMeasure(label: '100g', gramWeight: 100),
          FoodMeasure(label: unit, gramWeight: food.servingSizeGrams),
        ],
        source: 'Personal DB',
      );
      _amountType = unit;
      _amount.text = '1';
    });
  }

  double get _amountValue =>
      double.tryParse(_amount.text.trim().replaceAll(',', '.')) ?? 0;

  /// Every portion chip is its own portion. Tapping Large Piece, Medium
  /// Piece, a spoon or a cup sets the amount to one of that portion, so the
  /// macros change to match it. The old code kept the gram weight, so only
  /// the number moved and the macros stayed the same.
  void _pickMeasure(FoodMeasure measure) {
    if (_amountType == measure.label) return;
    setState(() {
      _amountType = measure.label;
      _amount.text = '1';
    });
  }

  /// One grams choice. It converts the current portion to grams instead of
  /// resetting the number, so the same food keeps its amount.
  void _pickGrams() {
    final FoodResult? food = _selected;
    final double grams = food?.gramsFor(_amountType, _amountValue) ?? 0;
    setState(() {
      _amountType = 'grams';
      if (grams > 0) _amount.text = _formatQuantity(grams);
    });
  }

  String _formatQuantity(double value) {
    if ((value - value.roundToDouble()).abs() < 0.001) {
      return value.round().toString();
    }
    return value.toStringAsFixed(2);
  }

  void _saveSelectedToVault(FoodResult food) {
    final AppState state = AppScope.read(context);
    final double? parsed = double.tryParse(
      _amount.text.trim().replaceAll(',', '.'),
    );
    final double quantity = parsed != null && parsed.isFinite && parsed > 0
        ? parsed
        : 100;
    final FoodMeasure? measure = food.measureFor(_amountType);
    final CustomFood draft = customFoodFromResult(
      food,
      id: state.uuid.v4(),
      measure: measure,
      quantity: quantity,
    );
    final String name = food.name.trim().toLowerCase();
    if (state.customFoods.any(
      (CustomFood item) =>
          item.name.trim().toLowerCase() == name &&
          (item.calories - draft.calories).abs() < 0.01 &&
          (item.servingSizeGrams - draft.servingSizeGrams).abs() < 0.01,
    )) {
      showToast(context, 'Already in your vault');
      return;
    }
    state.addCustomFood(draft);
    showToast(context, 'Saved to your vault');
  }

  void _submit() {
    final FoodResult? food = _selected;
    if (food == null) return;
    final double? parsed = double.tryParse(
      _amount.text.trim().replaceAll(',', '.'),
    );
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      showToast(context, 'Enter an amount above zero');
      return;
    }
    if (_amountType != 'grams' && food.measureFor(_amountType) == null) {
      showToast(context, 'Pick a portion again');
      return;
    }
    final double quantity = parsed;
    final NutrientSlice slice = food.nutrientsFor(_amountType, quantity);
    final FoodDraft draft = FoodDraft(
      name: food.name,
      amount: quantity,
      amountType: _amountType,
      calories: slice.calories,
      protein: slice.protein,
      carbs: slice.carbs,
      fats: slice.fats,
      sodium: slice.sodium,
    );
    if (widget.onPicked != null) {
      widget.onPicked!(draft);
    } else {
      AppScope.read(context).addLog(draft);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    final String query = _query.text.trim();
    final List<CustomFood> vault = query.isEmpty
        ? state.customFoods
        : _vaultMatches;
    final List<Recipe> recipes = widget.onPicked != null
        ? const <Recipe>[]
        : (query.isEmpty ? state.recipes : _recipeMatches);
    final Set<String> vaultNames = vault
        .map((CustomFood food) => food.name.trim().toLowerCase())
        .toSet();
    final List<FoodResult> global = (_report?.results ?? const <FoodResult>[])
        .where(
          (FoodResult food) =>
              !vaultNames.contains(food.name.trim().toLowerCase()),
        )
        .toList(growable: false);

    return SheetFrame(
      title: widget.title,
      subtitle: widget.subtitle,
      onClose: () => Navigator.of(context).pop(),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: p.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Icon(Icons.restaurant_rounded, size: 21, color: p.primary),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppField(
            controller: _query,
            hint: 'Search foods, recipes and databases...',
            onChanged: _onQueryChanged,
            fontSize: 14,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            prefix: Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Icon(Icons.search_rounded, size: 20, color: p.slateMuted),
            ),
            radius: 24,
          ),
          const SizedBox(height: 18),
          if (_selectedRecipe != null)
            _RecipeDetail(
              recipe: _selectedRecipe!,
              onBack: () => setState(() => _selectedRecipe = null),
              onLog: () => _logRecipe(_selectedRecipe!),
            )
          else if (_selected != null)
            _FoodDetail(
              food: _selected!,
              amount: _amount,
              amountType: _amountType,
              onPickMeasure: _pickMeasure,
              onPickGrams: _pickGrams,
              onBack: () => setState(() => _selected = null),
              onSubmit: _submit,
              actionLabel: widget.onPicked == null
                  ? 'Log Fuel'
                  : widget.pickLabel,
              onSaveToVault: () => _saveSelectedToVault(_selected!),
            )
          else ...<Widget>[
            Row(
              children: <Widget>[
                const Expanded(
                  child: SectionLabel('Your database', spacing: 2),
                ),
                Tooltip(
                  message: 'Create a custom fuel',
                  child: TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.only(left: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => showAppSheet<void>(
                      context: context,
                      builder: (BuildContext _) => const CustomDbSheet(),
                    ),
                    child: Text(
                      '+ CUSTOM',
                      maxLines: 1,
                      style: T.label(8.5, p.primary, spacing: 1.2),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (vault.isNotEmpty)
              for (final CustomFood food in vault) ...<Widget>[
                _VaultTile(food: food, onTap: () => _selectCustom(food)),
                const SizedBox(height: 8),
              ]
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  query.isEmpty
                      ? 'NO VAULT FOODS YET. ADD YOUR OWN WITH + CREATE CUSTOM FUEL.'
                      : 'NO VAULT FOOD MATCHES “$query”.',
                  textAlign: TextAlign.center,
                  style: T
                      .label(8, p.slateMuted, spacing: 1.2)
                      .copyWith(height: 1.5),
                ),
              ),
            if (recipes.isNotEmpty) ...<Widget>[
              const SizedBox(height: 18),
              const SectionLabel('Your recipes', spacing: 2),
              const SizedBox(height: 8),
              for (final Recipe recipe in recipes) ...<Widget>[
                _RecipeTile(recipe: recipe, onTap: () => _selectRecipe(recipe)),
                const SizedBox(height: 8),
              ],
            ],
            if (query.isNotEmpty) ...<Widget>[
              const SizedBox(height: 20),
              const SectionLabel('Best matches', spacing: 2),
              if (_report != null) ...<Widget>[
                const SizedBox(height: 7),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: <Widget>[
                    for (final MapEntry<String, int> entry
                        in _report!.counts.entries)
                      Text(
                        '${entry.key.toUpperCase()} ${entry.value}',
                        style: T.label(7, p.slateMuted, spacing: 1),
                      ),
                    for (final String source in _report!.pending)
                      Text(
                        '${source.toUpperCase()} SEARCHING',
                        style: T.label(7, p.slateMuted, spacing: 1),
                      ),
                    for (final String failed in _report!.failed)
                      Text(
                        '$failed UNAVAILABLE',
                        style: T.label(7, p.danger, spacing: 1),
                      ),
                    for (final String missing in _report!.unconfigured)
                      Text(
                        '$missing OPTIONAL',
                        style: T.label(7, p.slateMuted, spacing: 1),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              if (_searching && global.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 26),
                  child: Center(
                    child: SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.6,
                        color: p.primary,
                      ),
                    ),
                  ),
                ),
              if (global.isNotEmpty)
                for (final FoodResult food in global) ...<Widget>[
                  _ResultTile(food: food, onTap: () => _selectResult(food)),
                  const SizedBox(height: 8),
                ],
              if (_searching && global.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 10),
                  child: Text(
                    'MORE SOURCES ARE STILL SEARCHING…',
                    textAlign: TextAlign.center,
                    style: T
                        .label(7, p.slateMuted, spacing: 1)
                        .copyWith(height: 1.4),
                  ),
                ),
              if (_report != null && _report!.isComplete && global.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    vault.isEmpty && recipes.isEmpty
                        ? searchEmptyMessage(_report!)
                        : 'NO GLOBAL DATABASE MATCH. YOUR VAULT OR RECIPE MATCHES ARE ABOVE.',
                    textAlign: TextAlign.center,
                    style: T
                        .label(8, p.slateMuted, spacing: 1.2)
                        .copyWith(height: 1.5),
                  ),
                ),
            ] else ...<Widget>[
              const SizedBox(height: 18),
              Text(
                'YOUR VAULT AND RECIPES ARE READY TO LOG. TYPE 2 OR MORE '
                'CHARACTERS TO SEARCH OPEN FOOD FACTS, USDA AND SPOONACULAR '
                'AT THE SAME TIME. USDA AND SPOONACULAR ARE OPTIONAL KEYS IN '
                'SETTINGS → API KEYS.',
                textAlign: TextAlign.center,
                style: T
                    .label(8, p.slateMuted, spacing: 1.2)
                    .copyWith(height: 1.5),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// One row shape for a database food, a Vault food and a recipe.
///
/// Title, one macro line and one portion/source line. No lock, no badge stack
/// and no separate right-hand columns, so the same row reads the same at 320 px
/// and at 430 px.
class _FoodRow extends StatelessWidget {
  const _FoodRow({
    super.key,
    required this.title,
    required this.macros,
    required this.detail,
    required this.onTap,
  });

  final String title;
  final String macros;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            color: p.isDark ? p.subCard : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.title(13, p.foreground),
              ),
              const SizedBox(height: 5),
              Text(
                macros,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.body(11.5, p.slateSecondary, weight: FontWeight.w700),
              ),
              const SizedBox(height: 3),
              Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.label(7.2, p.slateMuted, spacing: 0.9),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.food, required this.onTap});

  final FoodResult food;
  final VoidCallback onTap;

  String get _macros {
    // The row speaks in the same portion the detail opens on, not always
    // per 100 g. One large egg reads 78 kcal, not 155 kcal.
    final NutrientSlice slice = food.nutrientsFor(food.primaryMeasure.label, 1);
    return '${slice.calories.round()} KCAL · ${slice.protein.round()} G PROTEIN';
  }

  String get _detail {
    final FoodMeasure portion = food.primaryMeasure;
    final String source = food.sourceLabel.toUpperCase();
    if ((portion.gramWeight - 100).abs() < 0.01) {
      return '$source · PER 100 G';
    }
    final String name = portion.label.toUpperCase();
    final bool namesGrams = RegExp(
      r'\d+(?:\.\d+)?\s*g\b',
      caseSensitive: false,
    ).hasMatch(portion.label);
    return namesGrams
        ? '$source · 1 $name'
        : '$source · 1 $name (${portion.gramWeight.round()} G)';
  }

  @override
  Widget build(BuildContext context) {
    return _FoodRow(
      key: ValueKey<String>('food-row-${food.name}'),
      title: food.name,
      macros: _macros,
      detail: _detail,
      onTap: onTap,
    );
  }
}

class _VaultTile extends StatelessWidget {
  const _VaultTile({required this.food, required this.onTap});

  final CustomFood food;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _FoodRow(
      key: ValueKey<String>('vault-row-${food.id}'),
      title: food.name,
      macros:
          '${food.calories.round()} KCAL · ${food.protein.round()} G PROTEIN',
      detail:
          'YOUR VAULT · ${food.servingSizeGrams.round()} G '
          '${food.unitName.toUpperCase()}',
      onTap: onTap,
    );
  }
}

class _RecipeTile extends StatelessWidget {
  const _RecipeTile({required this.recipe, required this.onTap});

  final Recipe recipe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final double protein = recipe.ingredients.fold<double>(
      0,
      (double sum, RecipeIngredient item) => sum + item.protein,
    );
    return _FoodRow(
      key: ValueKey<String>('recipe-row-${recipe.id}'),
      title: recipe.name,
      macros: '${recipe.calories.round()} KCAL · ${protein.round()} G PROTEIN',
      detail:
          'FLAVOR VAULT · ${recipe.ingredients.length} '
          '${recipe.ingredients.length == 1 ? 'ITEM' : 'ITEMS'}',
      onTap: onTap,
    );
  }
}

class _RecipeDetail extends StatelessWidget {
  const _RecipeDetail({
    required this.recipe,
    required this.onBack,
    required this.onLog,
  });

  final Recipe recipe;
  final VoidCallback onBack;
  final VoidCallback onLog;

  double get _protein => recipe.ingredients.fold(
    0,
    (double sum, RecipeIngredient item) => sum + item.protein,
  );

  double get _carbs => recipe.ingredients.fold(
    0,
    (double sum, RecipeIngredient item) => sum + item.carbs,
  );

  double get _fats => recipe.ingredients.fold(
    0,
    (double sum, RecipeIngredient item) => sum + item.fats,
  );

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.chartGreen.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: p.chartGreen.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      recipe.name.toUpperCase(),
                      style: T.title(17, p.foreground),
                    ),
                    const SizedBox(height: 8),
                    const PillTag(
                      text: 'Flavor Vault',
                      icon: Icons.menu_book_rounded,
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onBack,
                child: Text(
                  'CHANGE',
                  style: T.label(9, p.slateMuted, spacing: 1.2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: _MacroBox(
                  label: 'Calories',
                  value: '${recipe.calories.round()}',
                  unit: 'kcal',
                  color: p.chartOrange,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MacroBox(
                  label: 'Protein',
                  value: '${_protein.round()}',
                  unit: 'g',
                  color: p.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _MacroBox(
                  label: 'Carbs',
                  value: '${_carbs.round()}',
                  unit: 'g',
                  color: p.chartBlue,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MacroBox(
                  label: 'Fats',
                  value: '${_fats.round()}',
                  unit: 'g',
                  color: const Color(0xFFCA8A04),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const FieldLabel('Ingredients'),
          const SizedBox(height: 8),
          for (final RecipeIngredient item in recipe.ingredients)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.chartGreen,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${item.amount == item.amount.roundToDouble() ? item.amount.toInt() : item.amount} '
                      '${item.amountType} ${item.name}',
                      style: T.body(
                        11.5,
                        p.slateSecondary,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '${item.calories.round()} kcal',
                    style: T.label(7.5, p.slateMuted, spacing: 0.4),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          PrimaryButton(
            key: const ValueKey<String>('search-recipe-log'),
            label: 'Log whole recipe',
            icon: Icons.check_rounded,
            height: 52,
            fontSize: 10.5,
            onPressed: onLog,
          ),
        ],
      ),
    );
  }
}

class _FoodDetail extends StatelessWidget {
  const _FoodDetail({
    required this.food,
    required this.amount,
    required this.amountType,
    required this.onPickMeasure,
    required this.onPickGrams,
    required this.onBack,
    required this.onSubmit,
    required this.actionLabel,
    required this.onSaveToVault,
  });

  final FoodResult food;
  final TextEditingController amount;
  final String amountType;
  final ValueChanged<FoodMeasure> onPickMeasure;
  final VoidCallback onPickGrams;
  final VoidCallback onBack;
  final VoidCallback onSubmit;
  final String actionLabel;
  final VoidCallback onSaveToVault;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: amount,
      builder: (BuildContext context, TextEditingValue value, Widget? _) {
        final double quantity =
            double.tryParse(value.text.trim().replaceAll(',', '.')) ?? 0;
        final NutrientSlice slice = food.nutrientsFor(amountType, quantity);
        final double grams = food.gramsFor(amountType, quantity);
        return _buildCard(p, slice, grams);
      },
    );
  }

  List<FoodMeasure> _portionChoices() {
    final List<FoodMeasure> choices = <FoodMeasure>[];
    final Set<String> seen = <String>{};
    for (final FoodMeasure measure in food.measures) {
      final String key = measure.label.trim().toLowerCase();
      if (key == 'grams' || key == 'custom grams') continue;
      if (!seen.add(key)) continue;
      choices.add(measure);
    }
    if (!choices.any((FoodMeasure m) => (m.gramWeight - 100).abs() < 0.01)) {
      choices.insert(0, const FoodMeasure(label: '100 g', gramWeight: 100));
    }
    return choices;
  }

  Widget _buildCard(AppColors p, NutrientSlice slice, double grams) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: p.primary.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      food.name.toUpperCase(),
                      style: T.title(17, p.foreground),
                    ),
                    const SizedBox(height: 8),
                    PillTag(text: food.sourceLabel, icon: Icons.public_rounded),
                  ],
                ),
              ),
              TextButton(
                onPressed: onBack,
                child: Text(
                  'CHANGE',
                  style: T.label(9, p.slateMuted, spacing: 1.2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: _MacroBox(
                  label: 'Calories',
                  value: '${slice.calories.round()}',
                  unit: 'kcal',
                  color: p.chartOrange,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MacroBox(
                  label: 'Protein',
                  value: '${slice.protein.round()}',
                  unit: 'g',
                  color: p.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _MacroBox(
                  label: 'Carbs',
                  value: '${slice.carbs.round()}',
                  unit: 'g',
                  color: p.chartBlue,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MacroBox(
                  label: 'Fats',
                  value: '${slice.fats.round()}',
                  unit: 'g',
                  color: const Color(0xFFCA8A04),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const FieldLabel('Measurement type'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              ChipButton(
                label: 'Grams',
                active: amountType == 'grams',
                onTap: onPickGrams,
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 10,
                ),
              ),
              for (final FoodMeasure measure in _portionChoices())
                ChipButton(
                  label: measure.label,
                  active: amountType == measure.label,
                  onTap: () => onPickMeasure(measure),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 10,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: amount,
                  builder:
                      (
                        BuildContext context,
                        TextEditingValue value,
                        Widget? _,
                      ) {
                        return AppField(
                          controller: amount,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textAlign: TextAlign.center,
                          fontSize: 20,
                          hint: 'Amt',
                          radius: 24,
                        );
                      },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: PrimaryButton(
                  key: const ValueKey<String>('food-log-submit'),
                  label: actionLabel,
                  icon: Icons.check_rounded,
                  height: 58,
                  fontSize: 11,
                  onPressed: onSubmit,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '= ${grams.round()} g',
            key: const ValueKey<String>('food-detail-grams'),
            textAlign: TextAlign.center,
            style: T.label(9, p.slateMuted, spacing: 0.5),
          ),
          const SizedBox(height: 10),
          GlassButton(
            key: const ValueKey<String>('save-food-vault'),
            label: 'Save to vault',
            icon: Icons.bookmark_add_outlined,
            height: 44,
            onPressed: onSaveToVault,
          ),
        ],
      ),
    );
  }
}

class _MacroBox extends StatelessWidget {
  const _MacroBox({
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
  });

  final String label;
  final String value;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: p.isDark ? p.field : Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.toUpperCase(),
            style: T.label(7.5, p.slateMuted, spacing: 1.4),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(value, style: T.number(19, color)),
              const SizedBox(width: 3),
              Text(unit, style: T.label(8, p.slateMuted, spacing: 0)),
            ],
          ),
        ],
      ),
    );
  }
}
