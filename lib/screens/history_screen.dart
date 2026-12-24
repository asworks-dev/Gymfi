// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/day_summary.dart';
import '../models/workout.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/training_stats.dart';
import '../util/units.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/month_calendar.dart';
import '../sheets/day_status_sheet.dart';

/// Month-by-month training history: a summary, the month calendar and every
/// session with its exercises, sets and volume.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  bool get _atLatest {
    final DateTime now = DateTime.now();
    return _month.year == now.year && _month.month == now.month;
  }

  void _shift(int months) {
    final DateTime next = DateTime(_month.year, _month.month + months);
    final DateTime now = DateTime.now();
    if (next.isAfter(DateTime(now.year, now.month))) return;
    setState(() => _month = next);
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;
    final String unit = state.settings.unit;
    final List<WorkoutLog> logs = logsInMonth(state.workoutLogs, _month);
    final int sets = logs.fold<int>(0, (int sum, WorkoutLog log) => sum + sessionSets(log));
    final double volume = logs.fold<double>(
        0, (double sum, WorkoutLog log) => sum + sessionVolumeKg(log));
    final Set<int> marked = <int>{
      for (final WorkoutLog log in logs) parseDateKey(log.date).day,
      for (final MapEntry<String, String> entry in state.dayMarks.entries)
        if (entry.value == 'trained' &&
            parseDateKey(entry.key).year == _month.year &&
            parseDateKey(entry.key).month == _month.month)
          parseDateKey(entry.key).day,
    };

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: CenteredBody(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
                child: Row(
                  children: <Widget>[
                    RoundIconButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () => Navigator.of(context).pop(),
                      size: 38,
                      iconSize: 19,
                      radius: 13,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('HISTORY', style: T.display(20, p.foreground, spacing: -0.6)),
                          const SizedBox(height: 3),
                          Text(
                            'MONTH BY MONTH · EVERY SESSION',
                            style: T.label(7.5, p.slateMuted, spacing: 1.3),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragEnd: (DragEndDetails details) {
                    final double velocity = details.primaryVelocity ?? 0;
                    if (velocity.abs() < 260) return;
                    _shift(velocity > 0 ? -1 : 1);
                  },
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        GymCard(
                          radius: 22,
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  _Arrow(
                                    key: const ValueKey<String>('history-prev'),
                                    icon: Icons.chevron_left_rounded,
                                    label: 'Previous month',
                                    onTap: () => _shift(-1),
                                  ),
                                  Expanded(
                                    child: Text(
                                      monthTitle(_month).toUpperCase(),
                                      textAlign: TextAlign.center,
                                      style: T.title(14, p.foreground),
                                    ),
                                  ),
                                  _Arrow(
                                    key: const ValueKey<String>('history-next'),
                                    icon: Icons.chevron_right_rounded,
                                    label: 'Next month',
                                    onTap: _atLatest ? null : () => _shift(1),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: <Widget>[
                                  _MonthStat(label: 'Workouts', value: '${logs.length}'),
                                  _MonthStat(label: 'Time · est.', value: minutesLabel(sets * kMinutesPerSet)),
                                  _MonthStat(label: 'Sets', value: '$sets'),
                                  _MonthStat(
                                    label: 'Volume',
                                    value: compactNumber(fromKg(volume, unit)),
                                    unit: unit,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Container(height: 1, color: p.hairline),
                              const SizedBox(height: 10),
                              MonthCalendar(
                                month: _month,
                                markedDays: marked,
                                onTapDay: (DateTime day) => showAppSheet<void>(
                                  context: context,
                                  builder: (BuildContext _) =>
                                      DayStatusSheet(dateKey: dateKeyOf(day)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        _NutritionHistory(
                          summaries: state.daySummaries,
                          onOpen: (DaySummary summary) => showAppSheet<void>(
                            context: context,
                            builder: (BuildContext _) =>
                                _DaySummarySheet(summary: summary),
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (logs.isEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
                            decoration: BoxDecoration(
                              color: p.subCard,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: p.hairline),
                            ),
                            child: Column(
                              children: <Widget>[
                                Icon(Icons.calendar_month_outlined,
                                    size: 30, color: p.slateMuted),
                                const SizedBox(height: 12),
                                Text('NO SESSIONS THIS MONTH',
                                    textAlign: TextAlign.center,
                                    style: T.label(9.5, p.foreground, spacing: 1.3)),
                                const SizedBox(height: 5),
                                Text(
                                  'LOG A WORKOUT AND IT WILL SHOW UP HERE.',
                                  textAlign: TextAlign.center,
                                  style: T.label(7.5, p.slateMuted, spacing: 1.1),
                                ),
                              ],
                            ),
                          )
                        else ...<Widget>[
                          Text(
                            '${logs.length} WORKOUT${logs.length == 1 ? '' : 'S'}',
                            style: T.label(8, p.slateMuted, spacing: 1.4),
                          ),
                          const SizedBox(height: 10),
                          for (final WorkoutLog log in logs) ...<Widget>[
                            _SessionCard(log: log, unit: unit),
                            const SizedBox(height: 10),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NutritionHistory extends StatelessWidget {
  const _NutritionHistory({required this.summaries, required this.onOpen});

  final List<DaySummary> summaries;
  final ValueChanged<DaySummary> onOpen;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final List<DaySummary> recent = summaries.take(8).toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              'NUTRITION HISTORY',
              style: T.label(8, p.slateMuted, spacing: 1.4),
            ),
            const Spacer(),
            Text(
              '${summaries.length} ${summaries.length == 1 ? 'DAY' : 'DAYS'}',
              style: T.label(7, p.slateMuted, spacing: 1),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (recent.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: p.subCard,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.hairline),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.nightlight_round,
                  size: 20,
                  color: p.slateMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'THE APP CLOSES EACH DAY AT MIDNIGHT AND WRITES ITS FOODS, CALORIES AND PROTEIN HERE.',
                    style: T.label(7, p.slateMuted, spacing: 1),
                  ),
                ),
              ],
            ),
          )
        else
          for (final DaySummary summary in recent) ...<Widget>[
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: ValueKey<String>('history-summary-${summary.date}'),
                borderRadius: BorderRadius.circular(18),
                onTap: () => onOpen(summary),
                child: Ink(
                  padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
                  decoration: BoxDecoration(
                    color: p.subCard,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.hairline),
                  ),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 62,
                        child: Text(
                          shortDate(parseDateKey(summary.date)).toUpperCase(),
                          style: T.label(7.5, p.slateMuted, spacing: 0.7),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          summary.isEmpty
                              ? 'NO MEALS'
                              : summary.meals
                                    .map((DaySummaryMeal meal) => meal.name)
                                    .take(2)
                                    .join(', ')
                                    .toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.label(7.5, p.slateSecondary, spacing: 0.8),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${summary.calories.round()} KCAL',
                        style: T.label(7.5, p.foreground, spacing: 0.6),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${summary.protein.round()} G',
                        style: T.label(7.5, p.chartGreen, spacing: 0.6),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: p.slateMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class _DaySummarySheet extends StatelessWidget {
  const _DaySummarySheet({required this.summary});

  final DaySummary summary;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return SheetFrame(
      title: shortDate(parseDateKey(summary.date)),
      subtitle: 'Day summary · written by the app',
      onClose: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: p.subCard,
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
                        '${summary.calories.round()}',
                        style: T.number(24, p.foreground),
                      ),
                      Text(
                        'KCAL',
                        style: T.label(7, p.slateMuted, spacing: 1),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${summary.protein.round()}',
                        style: T.number(24, p.chartGreen),
                      ),
                      Text(
                        'G PROTEIN',
                        style: T.label(7, p.slateMuted, spacing: 1),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${summary.meals.length}',
                        style: T.number(24, p.foreground),
                      ),
                      Text(
                        'MEALS',
                        style: T.label(7, p.slateMuted, spacing: 1),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (summary.meals.isEmpty)
            Text(
              'NO MEALS WERE LOGGED ON THIS DAY.',
              style: T.label(8.5, p.slateMuted, spacing: 1.2),
            )
          else
            for (final DaySummaryMeal meal in summary.meals) ...<Widget>[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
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
                            meal.name.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.title(10.5, p.foreground),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${meal.amount.round()} ${meal.amountType}'
                                .toUpperCase(),
                            style: T.label(7, p.slateMuted, spacing: 0.9),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${meal.calories.round()} KCAL',
                      style: T.label(7.5, p.slateMuted, spacing: 0.7),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${meal.protein.round()} G',
                      style: T.label(7.5, p.chartGreen, spacing: 0.7),
                    ),
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({super.key, required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.3 : 1,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: p.subCard, shape: BoxShape.circle),
            child: Icon(icon, size: 18, color: p.foreground),
          ),
        ),
      ),
    );
  }
}

class _MonthStat extends StatelessWidget {
  const _MonthStat({required this.label, required this.value, this.unit = ''});

  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: T.number(18, p.foreground)),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              unit.isEmpty ? label.toUpperCase() : '${label.toUpperCase()} $unit',
              style: T.label(6.8, p.slateMuted, spacing: 0.8),
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.log, required this.unit});

  final WorkoutLog log;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final DateTime date = parseDateKey(log.date);
    final int sets = sessionSets(log);
    final double volume = sessionVolumeKg(log);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: p.subCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 44,
                padding: const EdgeInsets.symmetric(vertical: 5),
                decoration: BoxDecoration(
                  color: p.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: <Widget>[
                    Text(
                      weekdayShort(date).substring(0, 3).toUpperCase(),
                      style: T.label(8, p.primary, spacing: 0.6),
                    ),
                    Text('${date.day}', style: T.number(18, p.foreground)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(log.dayTitle.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.title(13, p.foreground)),
                    const SizedBox(height: 3),
                    Text(
                      '${log.exercises.length} EXERCISES · $sets SETS · '
                      '${compactNumber(fromKg(volume, unit))} $unit · '
                      '${minutesLabel(sets * kMinutesPerSet)}',
                      maxLines: 2,
                      style: T.label(7, p.slateMuted, spacing: 0.9),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (log.exercises.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Container(height: 1, color: p.hairline),
            const SizedBox(height: 6),
            for (final Exercise exercise in log.exercises)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: <Widget>[
                    SizedBox(
                      width: 28,
                      child: Text('${setsOf(exercise)}×',
                          style: T.number(10, p.slateMuted)),
                    ),
                    Expanded(
                      child: Text(
                        exercise.name.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.label(8.5, p.foreground, spacing: 0.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _loadLabel(exercise),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: T.label(7.5, p.slateMuted, spacing: 0.4),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// One exercise line in a saved session: every set when the log has them, the
/// old flat pair otherwise.
String _loadLabel(Exercise exercise) {
  if (exercise.performedSets.isNotEmpty) {
    return exercise.performedSets
        .map((PerformedSet set) => '${trimNumber(set.weight)}×${set.reps}')
        .join(' · ');
  }
  return exercise.weight > 0
      ? '${trimNumber(exercise.weight)} ${exercise.unit} × ${exercise.reps}'
      : '${exercise.reps} REPS';
}
