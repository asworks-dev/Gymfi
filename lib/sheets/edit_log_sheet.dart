// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/custom_food.dart';
import '../models/food_entry.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import 'search_sheet.dart';

class EditLogSheet extends StatefulWidget {
  const EditLogSheet({super.key, required this.entry, this.onSaveOverride});

  final FoodEntry entry;

  /// Used when editing an AI draft before it is logged.
  final ValueChanged<FoodEntry>? onSaveOverride;

  @override
  State<EditLogSheet> createState() => _EditLogSheetState();
}

class _EditLogSheetState extends State<EditLogSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.entry.name);
  late final TextEditingController _amount = TextEditingController(text: _trim(widget.entry.amount));
  late final TextEditingController _amountType = TextEditingController(text: widget.entry.amountType);
  late final TextEditingController _calories = TextEditingController(text: _trim(widget.entry.calories));
  late final TextEditingController _protein = TextEditingController(text: _trim(widget.entry.protein));
  late final TextEditingController _carbs = TextEditingController(text: _trim(widget.entry.carbs));
  late final TextEditingController _fats = TextEditingController(text: _trim(widget.entry.fats));
  late final TextEditingController _sodium = TextEditingController(text: _trim(widget.entry.sodium));
  late DateTime _when;

  @override
  void initState() {
    super.initState();
    _when = widget.entry.dateTime;
  }

  String get _timeLabel {
    final int hour = _when.hour % 12 == 0 ? 12 : _when.hour % 12;
    final String minute = _when.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${_when.hour < 12 ? 'AM' : 'PM'}';
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _when,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked != null && mounted) {
      setState(() {
        _when = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _when.hour,
          _when.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when),
    );
    if (picked != null && mounted) {
      setState(() {
        _when = DateTime(
          _when.year,
          _when.month,
          _when.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  static String _trim(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toString();

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _amountType.dispose();
    _calories.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fats.dispose();
    _sodium.dispose();
    super.dispose();
  }

  void _save() {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      showToast(context, 'Enter a food name');
      return;
    }
    double? nonNegative(TextEditingController field) {
      final double? value = double.tryParse(
        field.text.trim().replaceAll(',', '.'),
      );
      return value != null && value.isFinite && value >= 0 ? value : null;
    }

    final double? amount = double.tryParse(
      _amount.text.trim().replaceAll(',', '.'),
    );
    final double? calories = nonNegative(_calories);
    final double? protein = nonNegative(_protein);
    final double? carbs = nonNegative(_carbs);
    final double? fats = nonNegative(_fats);
    final double? sodium = nonNegative(_sodium);
    if (amount == null ||
        !amount.isFinite ||
        amount <= 0 ||
        calories == null ||
        protein == null ||
        carbs == null ||
        fats == null ||
        sodium == null) {
      showToast(context, 'Use an amount above zero and values from zero up');
      return;
    }
    final FoodEntry updated = widget.entry.copyWith(
      name: name,
      amount: amount,
      amountType: _amountType.text.trim().isEmpty ? 'grams' : _amountType.text.trim(),
      timestamp: _when.millisecondsSinceEpoch,
      calories: calories,
      protein: protein,
      carbs: carbs,
      fats: fats,
      sodium: sodium,
    );
    if (widget.onSaveOverride != null) {
      widget.onSaveOverride!(updated);
    } else {
      AppScope.read(context).updateLog(updated);
    }
    Navigator.of(context).pop();
  }

  void _swap() {
    showAppSheet<void>(
      context: context,
      builder: (BuildContext _) => SearchSheet(
        title: 'Swap Food',
        subtitle: 'Find a replacement for this entry',
        pickLabel: 'Use This Food',
        onPicked: (FoodDraft draft) {
          setState(() {
            _name.text = draft.name;
            _amount.text = _trim(draft.amount);
            _amountType.text = draft.amountType;
            _calories.text = _trim(draft.calories);
            _protein.text = _trim(draft.protein);
            _carbs.text = _trim(draft.carbs);
            _fats.text = _trim(draft.fats);
            _sodium.text = _trim(draft.sodium);
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final List<CustomFood> customFoods = AppScope.of(context).customFoods;

    return SheetFrame(
      title: 'Adjust Entry',
      subtitle: 'Refine your nutrition record',
      onClose: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const FieldLabel('Food name'),
              const Spacer(),
              TextButton.icon(
                onPressed: _swap,
                icon: Icon(Icons.search_rounded, size: 13, color: p.primary),
                label: Text('SWAP FOOD', style: T.label(8.5, p.primary, spacing: 1.2)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          AppField(controller: _name, hint: 'Food name'),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: TextButton.icon(
                  key: const ValueKey<String>('edit-log-date'),
                  onPressed: _pickDate,
                  icon: Icon(
                    Icons.calendar_today_rounded,
                    size: 14,
                    color: p.primary,
                  ),
                  label: Text(
                    shortDate(_when).toUpperCase(),
                    style: T.label(8.5, p.primary, spacing: 1),
                  ),
                ),
              ),
              Expanded(
                child: TextButton.icon(
                  key: const ValueKey<String>('edit-log-time'),
                  onPressed: _pickTime,
                  icon: Icon(
                    Icons.schedule_rounded,
                    size: 14,
                    color: p.primary,
                  ),
                  label: Text(
                    _timeLabel,
                    style: T.label(8.5, p.primary, spacing: 1),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const FieldLabel('Amount'),
                    const SizedBox(height: 6),
                    AppField(
                      controller: _amount,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const FieldLabel('Unit'),
                    const SizedBox(height: 6),
                    AppField(controller: _amountType),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    FieldLabel('Calories', color: p.chartOrange),
                    const SizedBox(height: 6),
                    AppField(
                      controller: _calories,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      fillColor: p.chartOrange.withValues(alpha: 0.06),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    FieldLabel('Protein', color: p.primary),
                    const SizedBox(height: 6),
                    AppField(
                      controller: _protein,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      fillColor: p.primary.withValues(alpha: 0.06),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const FieldLabel('Carbs'),
                    const SizedBox(height: 6),
                    AppField(
                      controller: _carbs,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      fontSize: 14,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const FieldLabel('Fats'),
                    const SizedBox(height: 6),
                    AppField(
                      controller: _fats,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      fontSize: 14,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const FieldLabel('Sodium'),
                    const SizedBox(height: 6),
                    AppField(
                      controller: _sodium,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      fontSize: 14,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          PrimaryButton(label: 'Update Fuel Record', onPressed: _save),
          if (customFoods.isNotEmpty) const SizedBox(height: 4),
        ],
      ),
    );
  }
}
