// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/custom_food.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/confirm_sheet.dart';

/// The Vault list and its detail editor. A row shows the name, one macro line
/// and one portion line; the whole row opens the editable detail.
class CustomDbSheet extends StatefulWidget {
  const CustomDbSheet({super.key});

  @override
  State<CustomDbSheet> createState() => _CustomDbSheetState();
}

class _CustomDbSheetState extends State<CustomDbSheet> {
  bool _showForm = false;
  CustomFood? _editing;

  final TextEditingController _name = TextEditingController();
  final TextEditingController _calories = TextEditingController();
  final TextEditingController _protein = TextEditingController();
  final TextEditingController _carbs = TextEditingController();
  final TextEditingController _fats = TextEditingController();
  final TextEditingController _sodium = TextEditingController();
  final TextEditingController _serving = TextEditingController(text: '100');
  final TextEditingController _unit = TextEditingController();

  static String _trim(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toString();

  @override
  void initState() {
    super.initState();
    for (final TextEditingController controller in <TextEditingController>[
      _name,
      _calories,
    ]) {
      controller.addListener(_refreshSaveButton);
    }
  }

  void _refreshSaveButton() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final TextEditingController controller in <TextEditingController>[
      _name,
      _calories,
      _protein,
      _carbs,
      _fats,
      _sodium,
      _serving,
      _unit,
    ]) {
      controller.removeListener(_refreshSaveButton);
      controller.dispose();
    }
    super.dispose();
  }

  void _reset() {
    _name.clear();
    _calories.clear();
    _protein.clear();
    _carbs.clear();
    _fats.clear();
    _sodium.clear();
    _serving.text = '100';
    _unit.clear();
  }

  void _openNew() {
    setState(() {
      _editing = null;
      _showForm = true;
      _reset();
    });
  }

  void _openFood(CustomFood food) {
    setState(() {
      _editing = food;
      _showForm = true;
      _name.text = food.name;
      _calories.text = _trim(food.calories);
      _protein.text = _trim(food.protein);
      _carbs.text = _trim(food.carbs);
      _fats.text = _trim(food.fats);
      _sodium.text = _trim(food.sodium);
      _serving.text = _trim(food.servingSizeGrams);
      _unit.text = food.servingUnitName ?? '';
    });
  }

  void _cancelForm() {
    setState(() {
      _showForm = false;
      _editing = null;
      _reset();
    });
  }

  void _save() {
    if (_name.text.trim().isEmpty || _calories.text.trim().isEmpty) return;
    final AppState state = AppScope.read(context);
    final CustomFood food = CustomFood(
      id: _editing?.id ?? state.uuid.v4(),
      name: _name.text.trim(),
      calories: double.tryParse(_calories.text.trim()) ?? 0,
      protein: double.tryParse(_protein.text.trim()) ?? 0,
      carbs: double.tryParse(_carbs.text.trim()) ?? 0,
      fats: double.tryParse(_fats.text.trim()) ?? 0,
      sodium: double.tryParse(_sodium.text.trim()) ?? 0,
      servingSizeGrams: double.tryParse(_serving.text.trim()) ?? 100,
      servingUnitName: _unit.text.trim().isEmpty ? null : _unit.text.trim(),
    );
    if (_editing == null) {
      state.addCustomFood(food);
    } else {
      state.updateCustomFood(food);
    }
    _cancelForm();
  }

  Future<void> _delete() async {
    final CustomFood? food = _editing;
    if (food == null) return;
    final bool remove = await showConfirmSheet(
      context,
      title: 'Delete this Vault food?',
      message:
          '${food.name} will be removed from the Vault. Meals already logged with it stay in your diary.',
      confirmLabel: 'Delete food',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (!remove || !mounted) return;
    AppScope.read(context).deleteCustomFood(food.id);
    _cancelForm();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    return SheetFrame(
      title: _showForm ? (_editing == null ? 'New Vault food' : 'Vault food') : 'Vault',
      subtitle: _showForm
          ? 'Nutrition and portion'
          : 'Your private food database',
      onClose: () => _showForm ? _cancelForm() : Navigator.of(context).pop(),
      child: _showForm ? _buildForm(p, state) : _buildList(p, state),
    );
  }

  Widget _buildList(AppColors p, AppState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Material(
          color: Colors.transparent,
          child: InkWell(
            key: const ValueKey<String>('vault-add'),
            borderRadius: BorderRadius.circular(24),
            onTap: _openNew,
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
                    'ADD NEW ENTRY',
                    style: T.label(10, p.primary, spacing: 1.6),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),
        Row(
          children: <Widget>[
            const SectionLabel('Registered items', spacing: 2),
            const Spacer(),
            Text(
              '${state.customFoods.length}',
              style: T.label(9, p.slateMuted, spacing: 1),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (state.customFoods.isEmpty)
          EmptyState(
            icon: Icons.add_rounded,
            text: 'Vault is currently empty',
            padding: const EdgeInsets.symmetric(vertical: 40),
          )
        else
          for (final CustomFood food in state.customFoods) ...<Widget>[
            _VaultRow(food: food, onTap: () => _openFood(food)),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _buildForm(AppColors p, AppState state) {
    final CustomFood? editing = _editing;
    final bool canSave =
        _name.text.trim().isNotEmpty && _calories.text.trim().isNotEmpty;
    final double serving = double.tryParse(_serving.text.trim()) ?? 100;
    final String portion = serving <= 0
        ? 'PER SERVING'
        : 'PER ${_trim(serving)} G${(editing?.unitName ?? '').isEmpty ? '' : ' · ${editing!.unitName}'}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (editing != null) ...<Widget>[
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
                Text(editing.name.toUpperCase(), style: T.title(15, p.foreground)),
                const SizedBox(height: 7),
                Text(
                  '${editing.calories.round()} KCAL · '
                  '${editing.protein.round()} G PROTEIN',
                  style: T.label(9, p.slateMuted, spacing: 1),
                ),
                const SizedBox(height: 4),
                Text(portion, style: T.label(7.5, p.slateMuted, spacing: 1.1)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionLabel('Nutrition', spacing: 2),
          const SizedBox(height: 12),
        ],
        const FieldLabel('Food item name'),
        const SizedBox(height: 6),
        AppField(
          key: const ValueKey<String>('vault-name'),
          controller: _name,
          hint: 'e.g. My Custom Shake',
        ),
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            Expanded(
              child: _numberField(
                'KCALS (per serving)',
                _calories,
                const ValueKey<String>('vault-calories'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _numberField(
                'PROTEIN (g)',
                _protein,
                const ValueKey<String>('vault-protein'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: _numberField(
                'CARBS (g)',
                _carbs,
                const ValueKey<String>('vault-carbs'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _numberField(
                'FATS (g)',
                _fats,
                const ValueKey<String>('vault-fats'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: _numberField(
                'SODIUM (mg)',
                _sodium,
                const ValueKey<String>('vault-sodium'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _numberField(
                'SERVING (g)',
                _serving,
                const ValueKey<String>('vault-serving'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const FieldLabel('Unit name'),
        const SizedBox(height: 6),
        AppField(
          key: const ValueKey<String>('vault-unit'),
          controller: _unit,
          hint: 'e.g. Piece, Bag, Cup',
        ),
        const SizedBox(height: 22),
        Row(
          children: <Widget>[
            if (editing != null) ...<Widget>[
              Expanded(
                child: TextButton(
                  key: const ValueKey<String>('vault-delete'),
                  onPressed: _delete,
                  child: Text(
                    'DELETE',
                    style: T.label(9.5, p.danger, spacing: 1.5),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: PrimaryButton(
                key: const ValueKey<String>('vault-save'),
                label: editing == null ? 'Add to Vault' : 'Save changes',
                height: 54,
                fontSize: 10,
                onPressed: canSave ? _save : null,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _numberField(
    String label,
    TextEditingController controller,
    Key key,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        FieldLabel(label),
        const SizedBox(height: 6),
        AppField(
          key: key,
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          fontSize: 14,
        ),
      ],
    );
  }
}

class _VaultRow extends StatelessWidget {
  const _VaultRow({required this.food, required this.onTap});

  final CustomFood food;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey<String>('vault-row-${food.id}'),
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
                      food.name.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.title(12.5, p.foreground),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${food.calories.round()} KCAL · '
                      '${food.protein.round()} G PROTEIN',
                      style: T.label(8.5, p.slateMuted, spacing: 1),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'PER ${food.servingSizeGrams.round()} G'
                      '${food.servingUnitName == null ? '' : ' · ${food.unitName.toUpperCase()}'}',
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
