// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../models/day_summary.dart';
import '../models/food_entry.dart';
import '../models/workout.dart';
import '../state/app_state.dart';
import '../strength/profile_adapter.dart';
import '../strength/ranking.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/muscles.dart';
import '../util/training_stats.dart';
import '../strength/standards.dart';
import '../util/units.dart';
import 'activity_heatmap.dart';
import 'body_map.dart';
import 'rank_body_map.dart';
import 'share_profile_row.dart';
import 'tier_style.dart';

const Size kShareCardSize = Size(340, 425);

enum ShareKind { streak, muscles, rank, food }

String shareKindLabel(ShareKind kind) => switch (kind) {
  ShareKind.streak => 'Streak',
  ShareKind.muscles => 'Muscles',
  ShareKind.rank => 'Rank',
  ShareKind.food => 'Food',
};

/// The image the share sheet writes as a PNG. Sized for a phone screen and
/// rendered from the live data, so it always matches the app.
class ShareCard extends StatelessWidget {
  const ShareCard({
    super.key,
    required this.kind,
    required this.state,
    this.days = 7,
  });

  final ShareKind kind;
  final AppState state;

  /// The history window for the food card. The other cards keep their own
  /// fixed windows.
  final int days;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final String unit = state.settings.unit;
    final String tone = state.settings.heatTone;
    final DateTime now = DateTime.now();

    return Container(
      width: kShareCardSize.width,
      height: kind == ShareKind.food
          ? 202 + days.clamp(7, 31) * 52
          : kShareCardSize.height,
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[p.cardStrong, p.background],
        ),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text('GYM', style: T.display(15, p.foreground, spacing: -0.8)),
              Text('FI', style: T.display(15, p.primary, spacing: -0.8)),
              const Spacer(),
              Text(
                weekdayMonthDay(now).toUpperCase(),
                style: T.label(7.5, p.slateMuted, spacing: 0.8),
              ),
            ],
          ),
          Expanded(
            child: switch (kind) {
              ShareKind.streak => _streak(context, p, unit, tone, now),
              ShareKind.muscles => _muscles(context, p, tone, now),
              ShareKind.rank => _rank(context, p, now),
              ShareKind.food => _food(context, p, unit, now, days.clamp(7, 31)),
            },
          ),
          Container(height: 1, color: p.hairline),
          const SizedBox(height: 12),
          ShareProfileRow(settings: state.settings),
        ],
      ),
    );
  }

  Widget _streak(
    BuildContext context,
    AppColors p,
    String unit,
    String tone,
    DateTime now,
  ) {
    final int streak = streakDays(state.workoutLogs, state.dayMarks, now);
    final DateTime weekStart = startOfWeek(now);
    final int weekSets = setsBetween(
      state.workoutLogs,
      weekStart,
      weekStart.add(const Duration(days: 6)),
    );
    final double volume30 = volumeKgBetween(
      state.workoutLogs,
      startOfDay(now).subtract(const Duration(days: 29)),
      now,
    );
    final Map<String, int> sets = setsByDate(state.workoutLogs);
    int levelFor(DateTime day) {
      final String key = dateKeyOf(day);
      final int logged = activityLevel(sets[key] ?? 0);
      if (logged > 0) return logged;
      return state.dayMarkFor(key) == 'trained' ? 1 : 0;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Spacer(flex: 2),
        Text('CONSISTENCY', style: T.label(8.5, p.slateMuted, spacing: 1.6)),
        const SizedBox(height: 2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Text('$streak', style: T.display(84, p.foreground, spacing: -4)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'DAY\nSTREAK',
                style: T.title(14, p.slateSecondary).copyWith(height: 1.15),
              ),
            ),
          ],
        ),
        const Spacer(flex: 2),
        ActivityHeatmap(
          start: heatmapStart(weeks: 14),
          weeks: 14,
          levelFor: levelFor,
          tone: tone,
          showWeekdays: false,
          showMonths: false,
        ),
        const Spacer(flex: 2),
        Row(
          children: <Widget>[
            _CardStat(label: 'Sessions', value: '${state.workoutLogs.length}'),
            _CardStat(label: 'This week', value: '$weekSets', unit: 'sets'),
            _CardStat(
              label: '30-day volume',
              value: compactNumber(fromKg(volume30, unit)),
              unit: unit,
            ),
          ],
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _rank(BuildContext context, AppColors p, DateTime now) {
    final StrengthProfile profile = strengthProfileFrom(state.settings);
    final StrengthReport report = buildStrengthReport(
      profile: profile,
      logs: state.workoutLogs,
      manualLifts: state.manualLifts,
    );
    final Map<String, Color> colors = rankMapColors(report);
    final Set<String> glows = rankMapGlows(report);
    final int ranked = report.muscles
        .where((MuscleStrength muscle) => muscle.hasData)
        .length;
    final int logged = report.lifts
        .where((LiftStrength lift) => lift.hasData)
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: 14),
        Text('STRENGTH RANK', style: T.label(8.5, p.slateMuted, spacing: 1.6)),
        const SizedBox(height: 3),
        Text(
          profile.isValid ? report.overall.label.toUpperCase() : 'UNRANKED',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: T.display(24, p.foreground, spacing: -0.8),
        ),
        Expanded(
          child: Row(
            children: <Widget>[
              Expanded(
                flex: 5,
                child: RankBodyMap(
                  sex: report.profile.sex,
                  colors: colors,
                  glows: glows,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 4,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    TierMedallion(
                      placement: report.overall,
                      size: 92,
                      idle: !profile.isValid,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      profile.isValid
                          ? report.overall.tier.label.toUpperCase()
                          : 'ADD YOUR PROFILE',
                      textAlign: TextAlign.center,
                      style: T.label(8, p.slateSecondary, spacing: 1.2),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      profile.isValid
                          ? '${(report.overall.progress * 100).round()}% TO ${report.overall.nextTier?.label.toUpperCase() ?? 'TOP'}'
                          : 'OPEN SETTINGS',
                      textAlign: TextAlign.center,
                      style: T.label(6.2, p.slateMuted, spacing: 0.8),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Row(
          children: <Widget>[
            _CardStat(label: 'Muscles ranked', value: '$ranked'),
            _CardStat(label: 'Lifts logged', value: '$logged'),
            _CardStat(
              label: 'Best tier',
              value: _bestTierLabel(report).toUpperCase(),
            ),
          ],
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  String _bestTierLabel(StrengthReport report) {
    int best = 0;
    for (final MuscleStrength muscle in report.muscles) {
      if (muscle.placement.tierIndex > best) best = muscle.placement.tierIndex;
    }
    return report.hasValidProfile ? kStrengthTiers[best].label : '—';
  }

  Widget _food(
    BuildContext context,
    AppColors p,
    String unit,
    DateTime now,
    int count,
  ) {
    final List<_FoodDay> days = _foodDays(now, count);
    final int meals = days.fold<int>(
      0,
      (int sum, _FoodDay day) => sum + day.meals.length,
    );
    final double kcal = days.fold<double>(
      0,
      (double sum, _FoodDay day) => sum + day.calories,
    );
    final double protein = days.fold<double>(
      0,
      (double sum, _FoodDay day) => sum + day.protein,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: 12),
        Text(
          'NUTRITION HISTORY',
          style: T.label(8.5, p.slateMuted, spacing: 1.6),
        ),
        const SizedBox(height: 2),
        Text(
          'LAST $count DAYS',
          style: T.display(24, p.foreground, spacing: -0.7),
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            _CardStat(label: 'Foods', value: '$meals'),
            _CardStat(
              label: 'Calories',
              value: compactNumber(kcal),
              unit: 'kcal',
            ),
            _CardStat(
              label: 'Protein',
              value: compactNumber(protein),
              unit: 'g',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(height: 1, color: p.hairline),
        const SizedBox(height: 6),
        Expanded(
          child: Column(
            children: <Widget>[
              for (final _FoodDay day in days)
                Expanded(
                  child: _FoodDayRow(day: day, unit: unit),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'APP-WRITTEN · NO AI',
          style: T.label(6.2, p.slateMuted, spacing: 0.9),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  List<_FoodDay> _foodDays(DateTime now, int count) {
    final List<_FoodDay> days = <_FoodDay>[];
    for (int i = 0; i < count; i++) {
      final DateTime date = DateTime(now.year, now.month, now.day - i);
      final String key = dateKeyOf(date);
      final DaySummary? summary = state.summaryForDateKey(key);
      final List<String> names = summary == null
          ? state
                .entriesForDateKey(key)
                .map((FoodEntry entry) => entry.name)
                .toList(growable: false)
          : summary.meals
                .map((DaySummaryMeal meal) => meal.name)
                .toList(growable: false);
      final double calories =
          summary?.calories ?? state.totalsForDateKey(key).calories;
      final double protein =
          summary?.protein ?? state.totalsForDateKey(key).protein;
      final WorkoutLog? workout = state.workoutLogForDateKey(key);
      days.add(
        _FoodDay(
          date: date,
          calories: calories,
          protein: protein,
          meals: names,
          workout: workout?.dayTitle ?? '',
          sets: workout == null ? 0 : sessionSets(workout),
          exercises: workout == null
              ? const <String>[]
              : workout.exercises.map(_exerciseLoad).toList(growable: false),
        ),
      );
    }
    return days;
  }

  /// `BENCH 3×8 @ 60/65/70 KG`, with the real per-set loads when they were
  /// logged. The food card uses this to show what was lifted, not only the
  /// session name.
  String _exerciseLoad(Exercise exercise) {
    final List<double> loads = exercise.performedSets
        .map((PerformedSet set) => set.weight)
        .where((double weight) => weight > 0)
        .toList(growable: false);
    final int sets = loads.isEmpty ? exercise.sets : loads.length;
    final String reps = exercise.reps.trim().isEmpty ? '—' : exercise.reps;
    final String load;
    if (loads.isEmpty) {
      load = exercise.weight > 0
          ? '${trimNumber(exercise.weight)} ${exercise.unit.toUpperCase()}'
          : 'BW';
    } else if (loads.every((double weight) => weight == loads.first)) {
      load = '${trimNumber(loads.first)} ${exercise.unit.toUpperCase()}';
    } else {
      load = '${loads.map(trimNumber).join('/')} ${exercise.unit.toUpperCase()}';
    }
    return '${exercise.name.toUpperCase()} $sets×$reps @ $load';
  }

  Widget _muscles(
    BuildContext context,
    AppColors p,
    String tone,
    DateTime now,
  ) {
    final Map<String, double> sets = muscleSetsBetween(
      state.workoutLogs,
      startOfDay(now).subtract(const Duration(days: 6)),
      now,
    );
    final Map<String, double> targets = muscleTargets(state.workoutSplit, 7);
    final Map<String, double> heat = <String, double>{
      for (final Muscle muscle in kMuscles)
        muscle.id: (targets[muscle.id] ?? 0) <= 0
            ? 0
            : ((sets[muscle.id] ?? 0) / targets[muscle.id]!).clamp(0.0, 1.0),
    };
    final List<Muscle> top =
        kMuscles.where((Muscle muscle) => (sets[muscle.id] ?? 0) > 0).toList()
          ..sort(
            (Muscle a, Muscle b) =>
                (sets[b.id] ?? 0).compareTo(sets[a.id] ?? 0),
          );
    final DateTime weekStart = startOfWeek(now);
    final int weekSets = setsBetween(
      state.workoutLogs,
      weekStart,
      weekStart.add(const Duration(days: 6)),
    );
    final int sessionsThisWeek = <String>{
      for (final WorkoutLog log in state.workoutLogs)
        if (!parseDateKey(log.date).isBefore(weekStart)) log.date,
    }.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: 16),
        Text('THIS WEEK', style: T.label(8.5, p.slateMuted, spacing: 1.6)),
        const SizedBox(height: 3),
        Text(
          'MUSCLES WORKED',
          style: T.display(25, p.foreground, spacing: -0.7),
        ),
        const SizedBox(height: 3),
        Text(
          top.isEmpty
              ? 'LOG A SESSION TO FILL THIS IN'
              : top
                    .take(3)
                    .map((Muscle m) => m.label.toUpperCase())
                    .join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: T.label(7.5, p.slateSecondary, spacing: 1),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Center(
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: 210,
                  child: BodyHeatMap(
                    sex: state.settings.sex,
                    tone: tone,
                    intensity: heat,
                  ),
                ),
              ),
            ),
          ),
        ),
        Row(
          children: <Widget>[
            _CardStat(label: 'Sets', value: '$weekSets'),
            _CardStat(label: 'Sessions', value: '$sessionsThisWeek'),
            _CardStat(
              label: 'Streak',
              value: '${streakDays(state.workoutLogs, state.dayMarks, now)}',
            ),
          ],
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}

class _FoodDay {
  const _FoodDay({
    required this.date,
    required this.calories,
    required this.protein,
    required this.meals,
    required this.workout,
    required this.sets,
    required this.exercises,
  });

  final DateTime date;
  final double calories;
  final double protein;
  final List<String> meals;
  final String workout;
  final int sets;
  final List<String> exercises;
}

class _FoodDayRow extends StatelessWidget {
  const _FoodDayRow({required this.day, required this.unit});

  final _FoodDay day;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final String foods = day.meals.isEmpty
        ? 'NO MEALS'
        : day.meals.length <= 2
        ? day.meals.join(', ')
        : '${day.meals.take(2).join(', ')} +${day.meals.length - 2}';
    final String training = day.workout.isEmpty
        ? 'NO SESSION'
        : '${day.workout.toUpperCase()} · ${day.sets} SETS';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 38,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  weekdayShort(day.date).substring(0, 3).toUpperCase(),
                  style: T.label(6.5, p.slateMuted, spacing: 0.7),
                ),
                Text('${day.date.day}', style: T.number(13, p.foreground)),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        training,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.label(6.2, p.slateMuted, spacing: 0.6),
                      ),
                    ),
                    Text(
                      '${day.calories.round()} KCAL',
                      style: T.label(6.6, p.foreground, spacing: 0.5),
                    ),
                  ],
                ),
                const SizedBox(height: 1),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        foods.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.label(6.4, p.slateSecondary, spacing: 0.5),
                      ),
                    ),
                    Text(
                      '${day.protein.round()} G',
                      style: T.label(6.6, p.chartGreen, spacing: 0.5),
                    ),
                  ],
                ),
                if (day.exercises.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 1),
                  Text(
                    day.exercises.length <= 2
                        ? day.exercises.join(' · ')
                        : '${day.exercises.take(2).join(' · ')} +${day.exercises.length - 2}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.label(5.8, p.foreground, spacing: 0.35),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardStat extends StatelessWidget {
  const _CardStat({required this.label, required this.value, this.unit = ''});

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
            child: Text(
              '$value${unit.isEmpty ? '' : ' $unit'}',
              style: T.number(18, p.foreground),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              label.toUpperCase(),
              style: T.label(6.8, p.slateMuted, spacing: 0.9),
            ),
          ),
        ],
      ),
    );
  }
}
