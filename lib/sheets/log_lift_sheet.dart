// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/exercise_catalog.dart';
import '../models/catalog_exercise.dart';
import '../models/manual_lift.dart';
import '../state/app_state.dart';
import '../strength/ranking.dart';
import '../strength/standards.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/units.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/muscle_glyph.dart';

/// Opens the PR sheet.
///
/// [muscleId] filters the list to one muscle and [liftId] jumps straight to the
/// amount screen with that reference lift chosen. [exercise] does the same for
/// any library exercise.
Future<void> showLogLiftSheet(
  BuildContext context, {
  String? muscleId,
  String? liftId,
  CatalogExercise? exercise,
}) => showAppSheet<void>(
  context: context,
  builder: (BuildContext _) =>
      LogLiftSheet(muscleId: muscleId, liftId: liftId, exercise: exercise),
);

/// Logs a PR for any exercise, not only the ten reference lifts.
///
/// The exercise comes from the bundled library or the user's own exercises. A
/// reference lift moves the muscle rank; every other exercise is saved to the
/// muscle's history and says so.
class LogLiftSheet extends StatefulWidget {
  const LogLiftSheet({super.key, this.muscleId, this.liftId, this.exercise});

  final String? muscleId;
  final String? liftId;
  final CatalogExercise? exercise;

  @override
  State<LogLiftSheet> createState() => _LogLiftSheetState();
}

/// The exercise the user chose, with the standard it scores against if any.
class _Choice {
  const _Choice({required this.name, required this.muscleId, this.standard});

  final String name;
  final String muscleId;
  final LiftStandard? standard;
}

class _LogLiftSheetState extends State<LogLiftSheet> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _weight = TextEditingController();
  final TextEditingController _reps = TextEditingController(text: '5');
  List<CatalogExercise> _library = ExerciseCatalog.loaded;
  String _query = '';
  String? _group;
  _Choice? _chosen;
  DateTime _date = DateTime.now();

  @override
  void initState() {
    super.initState();
    _group = widget.muscleId == null ? null : muscleGroupOf(widget.muscleId!);
    final CatalogExercise? exercise = widget.exercise;
    if (exercise != null) {
      _chosen = _choiceFor(exercise);
    } else if (widget.liftId != null) {
      final LiftStandard? standard = liftStandardById(widget.liftId!);
      if (standard != null) {
        _chosen = _Choice(
          name: standard.name,
          muscleId: standard.muscleId,
          standard: standard,
        );
      }
    }
    if (_library.isEmpty) {
      ExerciseCatalog.load().then((List<CatalogExercise> list) {
        if (mounted) setState(() => _library = list);
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _weight.dispose();
    _reps.dispose();
    super.dispose();
  }

  _Choice _choiceFor(CatalogExercise exercise) => _Choice(
    name: exercise.name,
    muscleId: exercise.primary,
    standard: liftForExerciseName(exercise.name),
  );

  double? get _weightValue =>
      double.tryParse(_weight.text.trim().replaceAll(',', '.'));

  int? get _repsValue => int.tryParse(_reps.text.trim());

  bool get _valid {
    final double? weight = _weightValue;
    final int? reps = _repsValue;
    return weight != null &&
        weight > 0 &&
        reps != null &&
        reps >= 1 &&
        reps <= 999;
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  void _save() {
    if (!_valid || _chosen == null) return;
    final AppState state = AppScope.read(context);
    final _Choice choice = _chosen!;
    state.addManualLift(
      ManualLift(
        id: state.uuid.v4(),
        liftId: choice.standard?.id ?? '',
        exerciseName: choice.name,
        muscleId: choice.muscleId,
        weightKg: toKg(_weightValue!, state.settings.unit),
        reps: _repsValue!,
        date: dateKeyOf(_date),
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;
    final String unit = state.settings.unit;
    return _chosen == null
        ? _buildPicker(state, p)
        : _buildAmount(state, p, unit, _chosen!);
  }

  Widget _buildPicker(AppState state, AppColors p) {
    final List<CatalogExercise> pool = <CatalogExercise>[
      ...state.customExercises,
      ..._library,
    ];
    final List<CatalogExercise> list = filterExercises(
      pool,
      query: _query,
      group: _group,
    );
    // Resolve the reference lift once per exercise: matching every name inside
    // the sort made a 500-row list block for seconds.
    final Map<String, LiftStandard?> standards = <String, LiftStandard?>{
      for (final CatalogExercise exercise in list)
        exercise.id: liftForExerciseName(exercise.name),
    };
    // The exercises that set a rank come first, then alphabetical.
    list.sort((CatalogExercise a, CatalogExercise b) {
      final bool ra = standards[a.id] != null;
      final bool rb = standards[b.id] != null;
      if (ra != rb) return ra ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    final bool loading = pool.isEmpty;

    return SheetFrame(
      title: 'Add a PR',
      subtitle: loading ? 'Loading library' : 'Pick an exercise',
      onClose: () => Navigator.of(context).pop(),
      scrollBody: false,
      bodyPadding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: AppField(
              key: const ValueKey<String>('pr-search'),
              controller: _search,
              hint: 'Search ${pool.length} exercises',
              autofocus: false,
              onChanged: (String value) => setState(() => _query = value),
              prefix: Icon(Icons.search_rounded, size: 18, color: p.slateMuted),
              suffix: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: Icon(
                        Icons.close_rounded,
                        size: 17,
                        color: p.slateMuted,
                      ),
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: <Widget>[
                for (final String group in kMuscleGroups) ...<Widget>[
                  ChipButton(
                    key: ValueKey<String>('pr-group-$group'),
                    label: group,
                    active: _group == group,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 8,
                    ),
                    onTap: () =>
                        setState(() => _group = _group == group ? null : group),
                  ),
                  const SizedBox(width: 7),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: loading
                ? Center(
                    child: SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: p.primary,
                      ),
                    ),
                  )
                : list.isEmpty
                ? const EmptyState(
                    icon: Icons.search_off_rounded,
                    text: 'No exercise matches these filters',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                    itemCount: list.length,
                    itemBuilder: (BuildContext context, int index) {
                      final CatalogExercise exercise = list[index];
                      return _ExerciseRow(
                        exercise: exercise,
                        ranks: standards[exercise.id] != null,
                        onTap: () =>
                            setState(() => _chosen = _choiceFor(exercise)),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildAmount(
    AppState state,
    AppColors p,
    String unit,
    _Choice choice,
  ) {
    final bool ranks = choice.standard != null;
    final Color tint = ranks ? p.primary : p.slateMuted;
    return SheetFrame(
      title: 'Add a PR',
      subtitle: muscleLabelOf(choice.muscleId),
      onClose: () => Navigator.of(context).pop(),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: p.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.primary.withValues(alpha: 0.2)),
        ),
        child: Center(
          child: MuscleGlyph(
            muscleId: choice.muscleId,
            sex: _sexOf(state),
            color: p.primary,
            size: 30,
          ),
        ),
      ),
      footer: PrimaryButton(
        key: const ValueKey<String>('log-lift-save'),
        label: 'Save PR',
        height: 52,
        onPressed: _valid ? _save : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            decoration: BoxDecoration(
              color: p.subCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.hairline),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'EXERCISE',
                        style: T.label(7, p.slateMuted, spacing: 1.4),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        choice.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.title(14, p.foreground),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  key: const ValueKey<String>('pr-change-exercise'),
                  onPressed: () => setState(() => _chosen = null),
                  child: Text(
                    'CHANGE',
                    style: T.label(7.5, p.primary, spacing: 1.1),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const FieldLabel('Weight'),
                    const SizedBox(height: 6),
                    AppField(
                      key: const ValueKey<String>('log-lift-weight'),
                      controller: _weight,
                      hint: '00.0',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      fontSize: 18,
                      onChanged: (_) => setState(() {}),
                      suffix: _UnitLabel(text: unit),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const FieldLabel('Reps'),
                    const SizedBox(height: 6),
                    AppField(
                      key: const ValueKey<String>('log-lift-reps'),
                      controller: _reps,
                      hint: '5',
                      keyboardType: TextInputType.number,
                      fontSize: 18,
                      onChanged: (_) => setState(() {}),
                      suffix: const _UnitLabel(text: 'reps'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const FieldLabel('Date'),
          const SizedBox(height: 6),
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: const ValueKey<String>('log-lift-date'),
              borderRadius: BorderRadius.circular(14),
              onTap: _pickDate,
              child: Ink(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                decoration: BoxDecoration(
                  color: p.field,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.hairline),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 15,
                      color: p.slateMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        longDate(_date),
                        style: T.title(13, p.foreground),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: p.slateMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: tint.withValues(alpha: 0.22)),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  ranks
                      ? Icons.military_tech_rounded
                      : Icons.bookmark_added_rounded,
                  size: 14,
                  color: tint,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ranks
                        ? 'THIS PR SETS YOUR ${muscleLabelOf(choice.muscleId).toUpperCase()} RANK.'
                        : 'SAVED TO YOUR ${muscleLabelOf(choice.muscleId).toUpperCase()} HISTORY. '
                              'ONLY THE ${choice.standard?.name.toUpperCase() ?? _referenceName(choice.muscleId)} SETS THE RANK.',
                    style: T
                        .label(7, ranks ? p.primary : p.slateMuted, spacing: 1)
                        .copyWith(height: 1.55),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'ESTIMATED 1RM IS CALCULATED FROM WEIGHT AND REPS (1-10). '
            'THE ENTRY STAYS ON THIS DEVICE.',
            style: T
                .label(7.5, p.slateMuted, spacing: 1.1)
                .copyWith(height: 1.55),
          ),
        ],
      ),
    );
  }
}

String _referenceName(String muscleId) {
  for (final LiftStandard lift in kLiftStandards) {
    if (lift.muscleId == muscleId) return lift.name.toUpperCase();
  }
  return 'REFERENCE LIFT';
}

/// The sex used for the body mark. Defaults to male when the profile is broken.
String _sexOf(AppState state) =>
    state.settings.sex == 'female' ? 'female' : 'male';

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({
    required this.exercise,
    required this.ranks,
    required this.onTap,
  });

  final CatalogExercise exercise;
  final bool ranks;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey<String>('pr-exercise-${exercise.id}'),
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.fromLTRB(13, 11, 12, 11),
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
                        exercise.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.title(13, p.foreground),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${muscleLabelOf(exercise.primary).toUpperCase()} · '
                        '${exercise.equipment.toUpperCase()}'
                        '${exercise.custom ? ' · YOURS' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.label(7, p.slateMuted, spacing: 0.9),
                      ),
                    ],
                  ),
                ),
                if (ranks) ...<Widget>[
                  PillTag(
                    text: 'Sets rank',
                    icon: Icons.military_tech_rounded,
                    fontSize: 6.6,
                  ),
                  const SizedBox(width: 8),
                ],
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: p.slateMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UnitLabel extends StatelessWidget {
  const _UnitLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: Center(
        widthFactor: 1,
        child: Text(
          text.toUpperCase(),
          style: T.label(8, p.slateMuted, spacing: 1),
        ),
      ),
    );
  }
}
