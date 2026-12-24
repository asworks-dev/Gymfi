// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/food_entry.dart';
import '../models/recipe.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/recipe_drafts.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/confirm_sheet.dart';
import 'search_sheet.dart';

class RecipesSheet extends StatefulWidget {
  const RecipesSheet({super.key});

  @override
  State<RecipesSheet> createState() => _RecipesSheetState();
}

class _RecipesSheetState extends State<RecipesSheet> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _notes = TextEditingController();
  List<RecipeIngredient> _ingredients = <RecipeIngredient>[];
  final Map<int, TextEditingController> _logAmounts =
      <int, TextEditingController>{};

  bool _creating = false;
  Recipe? _editing;
  Recipe? _viewing;
  Recipe? _logging;

  static String _trim(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    for (final TextEditingController controller in _logAmounts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _startCreating() {
    setState(() {
      _creating = true;
      _editing = null;
      _viewing = null;
      _logging = null;
      _resetForm();
    });
  }

  void _resetForm() {
    _name.clear();
    _notes.clear();
    _ingredients = <RecipeIngredient>[];
  }

  void _openDetail(Recipe recipe) {
    setState(() {
      _viewing = recipe;
      _creating = false;
      _editing = null;
      _logging = null;
    });
  }

  void _editRecipe(Recipe recipe) {
    setState(() {
      _creating = true;
      _editing = recipe;
      _viewing = null;
      _logging = null;
      _name.text = recipe.name;
      _notes.text = recipe.instructions;
      _ingredients = recipe.ingredients.toList(growable: true);
    });
  }

  void _saveRecipe() {
    if (_name.text.trim().isEmpty || _ingredients.isEmpty) return;
    final AppState state = AppScope.read(context);
    final Recipe recipe = Recipe(
      id: _editing?.id ?? state.uuid.v4(),
      name: _name.text.trim(),
      ingredients: _ingredients,
      instructions: _notes.text.trim(),
      timestamp: _editing?.timestamp ?? DateTime.now().millisecondsSinceEpoch,
    );
    if (_editing == null) {
      state.addRecipe(recipe);
    } else {
      state.updateRecipe(recipe);
    }
    setState(() {
      _creating = false;
      _editing = null;
      _viewing = recipe;
      _resetForm();
    });
  }

  void _startLogging(Recipe recipe) {
    for (final TextEditingController controller in _logAmounts.values) {
      controller.dispose();
    }
    _logAmounts.clear();
    for (int index = 0; index < recipe.ingredients.length; index++) {
      _logAmounts[index] = TextEditingController(
        text: _trim(recipe.ingredients[index].amount),
      );
    }
    setState(() {
      _logging = recipe;
      _viewing = recipe;
      _creating = false;
      _editing = null;
    });
  }

  void _logRecipe() {
    final Recipe? recipe = _logging;
    if (recipe == null) return;
    final Map<int, String> amounts = <int, String>{
      for (final MapEntry<int, TextEditingController> entry
          in _logAmounts.entries)
        entry.key: entry.value.text,
    };
    final List<FoodDraft> drafts = buildRecipeDrafts(recipe, amounts);
    AppScope.read(context).addLogs(drafts);
    showToast(
      context,
      '${drafts.length} item${drafts.length == 1 ? '' : 's'} logged',
    );
    Navigator.of(context).pop();
  }

  Future<void> _deleteRecipe(Recipe recipe) async {
    final bool remove = await showConfirmSheet(
      context,
      title: 'Delete this recipe?',
      message:
          '${recipe.name} will be removed from the Flavor Vault. Meals already logged from it stay in your diary.',
      confirmLabel: 'Delete recipe',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (!remove || !mounted) return;
    AppScope.read(context).deleteRecipe(recipe.id);
    setState(() {
      _viewing = null;
      _creating = false;
      _editing = null;
    });
  }

  void _addIngredient() {
    final AppState state = AppScope.read(context);
    showAppSheet<void>(
      context: context,
      builder: (BuildContext _) => SearchSheet(
        title: 'Add Ingredient',
        subtitle: 'Pick a food for this recipe',
        pickLabel: 'Add to Recipe',
        onPicked: (FoodDraft draft) {
          setState(() {
            _ingredients = <RecipeIngredient>[
              ..._ingredients,
              RecipeIngredient(
                id: state.uuid.v4(),
                name: draft.name,
                amount: draft.amount,
                calories: draft.calories,
                protein: draft.protein,
                carbs: draft.carbs,
                fats: draft.fats,
                sodium: draft.sodium,
                amountType: draft.amountType,
              ),
            ];
          });
        },
      ),
    );
  }

  Future<void> _editAmount(int index) async {
    final RecipeIngredient ingredient = _ingredients[index];
    final TextEditingController controller = TextEditingController(
      text: _trim(ingredient.amount),
    );
    final double? amount = await showDialog<double>(
      context: context,
      builder: (BuildContext dialogContext) {
        final AppColors p = dialogContext.palette;
        return AlertDialog(
          backgroundColor: p.sheet,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          title: Text('AMOUNT', style: T.title(16, p.foreground)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                ingredient.name.toUpperCase(),
                style: T.label(8, p.slateMuted, spacing: 1),
              ),
              const SizedBox(height: 10),
              AppField(
                key: const ValueKey<String>('recipe-amount-field'),
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textAlign: TextAlign.center,
                fontSize: 18,
              ),
              const SizedBox(height: 6),
              Text(
                ingredient.amountType.toUpperCase(),
                style: T.label(7.5, p.slateMuted, spacing: 1),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                'CANCEL',
                style: T.label(9, p.slateMuted, spacing: 1.2),
              ),
            ),
            TextButton(
              key: const ValueKey<String>('recipe-amount-save'),
              onPressed: () {
                final double? value = double.tryParse(controller.text.trim());
                if (value == null || value <= 0) return;
                Navigator.of(dialogContext).pop(value);
              },
              child: Text(
                'SAVE',
                style: T.label(9, p.primary, spacing: 1.2),
              ),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (amount == null || amount <= 0 || !mounted) return;
    setState(() {
      _ingredients[index] = _ingredients[index].scaledTo(amount);
    });
  }

  void _closeOrBack() {
    if (_logging != null) {
      setState(() => _logging = null);
      return;
    }
    if (_creating) {
      setState(() {
        _creating = false;
        _editing = null;
        _resetForm();
      });
      return;
    }
    if (_viewing != null) {
      setState(() => _viewing = null);
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    final String title = _logging != null
        ? 'Confirm Meal'
        : _creating
        ? (_editing == null ? 'New Recipe' : 'Edit Recipe')
        : _viewing != null
        ? 'Recipe'
        : 'Flavor Vault';
    final String subtitle = _logging != null
        ? 'Adjust quantities for this log'
        : _creating
        ? 'Craft your signature dish'
        : _viewing != null
        ? 'Ingredients and totals'
        : 'Your personal collection';

    return SheetFrame(
      title: title,
      subtitle: subtitle,
      onClose: _closeOrBack,
      child: _logging != null
          ? _buildLogging(p)
          : _creating
          ? _buildCreating(p)
          : _viewing != null
          ? _buildDetail(p, state, _viewing!)
          : _buildList(p, state),
    );
  }

  Widget _buildList(AppColors p, AppState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Material(
          color: Colors.transparent,
          child: InkWell(
            key: const ValueKey<String>('recipe-add'),
            borderRadius: BorderRadius.circular(24),
            onTap: _startCreating,
            child: Ink(
              padding: const EdgeInsets.symmetric(vertical: 20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: p.primary.withValues(alpha: 0.3),
                  width: 1.6,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(Icons.add_rounded, size: 18, color: p.primary),
                  const SizedBox(width: 8),
                  Text(
                    'CRAFT NEW RECIPE',
                    style: T.label(10, p.primary, spacing: 1.6),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        if (state.recipes.isEmpty)
          EmptyState(
            icon: Icons.menu_book_rounded,
            text: 'No saved recipes yet...',
            padding: const EdgeInsets.symmetric(vertical: 56),
          )
        else
          for (final Recipe recipe in state.recipes) ...<Widget>[
            _RecipeRow(recipe: recipe, onTap: () => _openDetail(recipe)),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _buildDetail(AppColors p, AppState state, Recipe recipe) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(
            color: p.isDark ? p.subCard : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: p.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(recipe.name.toUpperCase(), style: T.title(16, p.foreground)),
              const SizedBox(height: 7),
              Text(
                '${recipe.calories.round()} KCAL · '
                '${recipe.protein.round()} G PROTEIN',
                style: T.label(9, p.slateMuted, spacing: 1),
              ),
              const SizedBox(height: 4),
              Text(
                '${recipe.ingredients.length} '
                '${recipe.ingredients.length == 1 ? 'INGREDIENT' : 'INGREDIENTS'}',
                style: T.label(7.5, p.slateMuted, spacing: 1.1),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const SectionLabel('Ingredients', spacing: 2),
        const SizedBox(height: 12),
        if (recipe.ingredients.isEmpty)
          Text(
            'NO INGREDIENTS SAVED',
            style: T.label(8.5, p.slateMuted, spacing: 1.2),
          )
        else
          for (int index = 0; index < recipe.ingredients.length; index++) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: p.isDark ? p.subCard : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: p.hairline),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          recipe.ingredients[index].name.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.title(11.5, p.foreground),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${_trim(recipe.ingredients[index].amount)} '
                          '${recipe.ingredients[index].amountType.toUpperCase()}',
                          style: T.label(7.5, p.slateMuted, spacing: 1),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${recipe.ingredients[index].calories.round()} KCAL',
                    style: T.label(8, p.slateMuted, spacing: 0.8),
                  ),
                ],
              ),
            ),
          ],
        if (recipe.instructions.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: p.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: p.primary.withValues(alpha: 0.12)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'PREP NOTES',
                  style: T.label(8.5, p.primary, spacing: 1.5),
                ),
                const SizedBox(height: 6),
                Text(
                  '"${recipe.instructions}"',
                  style: T.quote(12, p.slateSecondary),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),
        PrimaryButton(
          key: const ValueKey<String>('recipe-log'),
          label: 'Log this recipe',
          onPressed: () => _startLogging(recipe),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: GlassButton(
                key: const ValueKey<String>('recipe-edit'),
                label: 'Edit',
                icon: Icons.edit_rounded,
                height: 48,
                onPressed: () => _editRecipe(recipe),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GlassButton(
                label: 'Delete',
                icon: Icons.delete_outline_rounded,
                height: 48,
                onPressed: () => _deleteRecipe(recipe),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCreating(AppColors p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const FieldLabel('Recipe name'),
        const SizedBox(height: 6),
        AppField(
          key: const ValueKey<String>('recipe-name'),
          controller: _name,
          hint: "e.g. Master's Protein Oats",
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 22),
        Row(
          children: <Widget>[
            const SectionLabel('Ingredients', spacing: 1.5),
            const Spacer(),
            RoundIconButton(
              key: const ValueKey<String>('recipe-add-ingredient'),
              icon: Icons.add_rounded,
              onTap: _addIngredient,
              size: 36,
              iconSize: 18,
              background: p.primary.withValues(alpha: 0.1),
              color: p.primary,
              border: false,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_ingredients.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 34),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.hairline),
            ),
            child: Center(
              child: Text(
                'YOUR RECIPE IS EMPTY',
                style: T.label(9, p.slateMuted, spacing: 1.5),
              ),
            ),
          )
        else
          for (int index = 0; index < _ingredients.length; index++) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
              decoration: BoxDecoration(
                color: p.isDark ? p.subCard : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: p.hairline),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _ingredients[index].name.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.title(11.5, p.foreground),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${_trim(_ingredients[index].amount)} '
                          '${_ingredients[index].amountType}'
                              .toUpperCase(),
                          style: T.label(7.5, p.slateMuted, spacing: 1),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: ValueKey<String>('recipe-amount-$index'),
                    tooltip: 'Change amount',
                    onPressed: () => _editAmount(index),
                    icon: Icon(
                      Icons.edit_rounded,
                      size: 16,
                      color: p.slateMuted,
                    ),
                  ),
                  IconButton(
                    key: ValueKey<String>('recipe-remove-$index'),
                    onPressed: () => setState(() {
                      _ingredients = <RecipeIngredient>[
                        for (int i = 0; i < _ingredients.length; i++)
                          if (i != index) _ingredients[i],
                      ];
                    }),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 17,
                      color: p.slateMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        const SizedBox(height: 20),
        const FieldLabel('Instructions / Notes'),
        const SizedBox(height: 6),
        AppField(
          key: const ValueKey<String>('recipe-notes'),
          controller: _notes,
          hint: 'How do you prepare it?',
          maxLines: 4,
          fontSize: 13,
        ),
        const SizedBox(height: 24),
        PrimaryButton(
          key: const ValueKey<String>('recipe-save'),
          label: _editing == null ? 'Create Recipe' : 'Save changes',
          onPressed: (_name.text.trim().isEmpty || _ingredients.isEmpty)
              ? null
              : _saveRecipe,
        ),
      ],
    );
  }

  Widget _buildLogging(AppColors p) {
    final Recipe recipe = _logging!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int index = 0; index < recipe.ingredients.length; index++) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: p.subCard,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.hairline),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        recipe.ingredients[index].name.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.title(11.5, p.foreground),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        recipe.ingredients[index].amountType.toUpperCase(),
                        style: T.label(7.5, p.slateMuted, spacing: 1),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 88,
                  child: AppField(
                    controller: _logAmounts[index]!,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textAlign: TextAlign.center,
                    fontSize: 14,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (recipe.instructions.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: p.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: p.primary.withValues(alpha: 0.12)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'PREP NOTES',
                  style: T.label(8.5, p.primary, spacing: 1.5),
                ),
                const SizedBox(height: 6),
                Text(
                  '"${recipe.instructions}"',
                  style: T.quote(12, p.slateSecondary),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),
        PrimaryButton(
          key: const ValueKey<String>('recipe-log-now'),
          label: 'Log Meal Now',
          onPressed: _logRecipe,
        ),
      ],
    );
  }
}

class _RecipeRow extends StatelessWidget {
  const _RecipeRow({required this.recipe, required this.onTap});

  final Recipe recipe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey<String>('recipe-row-${recipe.id}'),
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          decoration: BoxDecoration(
            color: p.isDark ? p.subCard : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: p.hairline),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      recipe.name.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.title(12.5, p.foreground),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${recipe.calories.round()} KCAL · '
                      '${recipe.protein.round()} G PROTEIN',
                      style: T.label(8.5, p.slateMuted, spacing: 1),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${recipe.ingredients.length} '
                      '${recipe.ingredients.length == 1 ? 'INGREDIENT' : 'INGREDIENTS'}',
                      style: T.label(7, p.slateMuted, spacing: 1),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: p.slateMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
