// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/user_settings.dart';
import '../models/weight_entry.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/units.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/settings_ui.dart';

Future<void> showDailyFuelSheet(BuildContext context) => showAppSheet<void>(
  context: context,
  builder: (BuildContext _) => const DailyFuelSheet(),
);

/// One editor for both daily targets, with the suggested targets inside it.
class DailyFuelSheet extends StatefulWidget {
  const DailyFuelSheet({super.key});

  @override
  State<DailyFuelSheet> createState() => _DailyFuelSheetState();
}

class _DailyFuelSheetState extends State<DailyFuelSheet> {
  final TextEditingController _calories = TextEditingController();
  final TextEditingController _protein = TextEditingController();
  bool _ready = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    final UserSettings settings = _settings;
    _calories.text = settings.dailyCalories.toString();
    _protein.text = settings.dailyProtein.toString();
    _ready = true;
  }

  UserSettings get _settings => AppScope.read(context).settings;

  double get _currentWeightKg {
    final AppState state = AppScope.read(context);
    final List<WeightEntry> weights = state.weightsOldestFirst;
    if (weights.isEmpty) return state.settings.weightKg;
    return weights.last.weight;
  }

  @override
  void dispose() {
    _calories.dispose();
    _protein.dispose();
    super.dispose();
  }

  void _useSuggested() {
    final AppState state = AppScope.read(context);
    setState(() {
      _calories.text = suggestedCalories(
        _currentWeightKg,
        state.settings.goal,
      ).toString();
      _protein.text = suggestedProtein(
        _currentWeightKg,
        state.settings.goal,
      ).toString();
      _error = null;
    });
  }

  void _save() {
    final int? calories = int.tryParse(_calories.text.trim());
    final int? protein = int.tryParse(_protein.text.trim());
    if (calories == null || calories < 800 || calories > 8000) {
      setState(() => _error = 'Calories must be between 800 and 8000 kcal.');
      return;
    }
    if (protein == null || protein < 30 || protein > 500) {
      setState(() => _error = 'Protein must be between 30 and 500 g.');
      return;
    }
    final AppState state = AppScope.read(context);
    state.saveSettings(
      state.settings.copyWith(dailyCalories: calories, dailyProtein: protein),
    );
    showToast(context, 'Daily targets saved');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    final int suggestedKcal = suggestedCalories(
      _currentWeightKg,
      state.settings.goal,
    );
    final int suggestedGrams = suggestedProtein(
      _currentWeightKg,
      state.settings.goal,
    );
    return SheetFrame(
      title: 'Daily fuel',
      subtitle: 'Calories and protein targets',
      onClose: () => Navigator.of(context).pop(),
      bodyPadding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      footer: PrimaryButton(
        key: const ValueKey<String>('save-daily-fuel'),
        label: 'Save targets',
        height: 52,
        onPressed: _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'THESE TARGETS DRIVE THE CALORIE AND PROTEIN RINGS ON THE HOME PAGE.',
            style: T
                .label(7.2, p.slateMuted, spacing: 0.8)
                .copyWith(height: 1.55),
          ),
          const SizedBox(height: 16),
          DailyFuelFields(
            calories: _calories,
            protein: _protein,
            suggestedCalories: suggestedKcal,
            suggestedProtein: suggestedGrams,
            suggestionLabel:
                'FOR ${formatWeight(_currentWeightKg, state.settings.unit).toUpperCase()} · ${goalLabel(state.settings.goal).toUpperCase()}',
            onUseSuggested: _useSuggested,
            error: _error,
          ),
        ],
      ),
    );
  }
}
