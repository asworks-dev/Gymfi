// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.
// Contains parts adapted from GymMane 2.7.0 (Copyright (C) 2026 InlitX,
// GPL-3.0-only with its section 7(b) attribution term). See CREDITS.md.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/routine.dart';
import '../models/workout.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/training_stats.dart';
import '../util/units.dart';
import '../widgets/activity_heatmap.dart';
import '../widgets/app_sheet.dart';
import '../widgets/circle_progress.dart';
import '../widgets/common.dart';
import '../widgets/week_strip.dart';
import '../sheets/day_status_sheet.dart';
import '../sheets/heat_tone_sheet.dart';
import 'activity_screen.dart';

/// Consistency: the focus card, the week strip, this week's numbers and the
/// activity grid. Modelled on GymMane 2.7.0's home page, in GymFi's palette.
class ConsistencyScreen extends StatelessWidget {
  const ConsistencyScreen({super.key, required this.onOpenTrain});

  final VoidCallback onOpenTrain;

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;
    final DateTime today = DateTime.now();
    final String todayKey = dateKeyOf(today);
    final DateTime weekStart = startOfWeek(today);
    final DateTime weekEnd = weekStart.add(const Duration(days: 6));
    final List<WorkoutDay> days = state.workoutSplit.days;
    final WorkoutLog? todayLog = state.workoutLogForDateKey(todayKey);
    final String unit = state.settings.unit;
    final String tone = state.settings.heatTone;

    final double weekVolume = volumeKgBetween(state.workoutLogs, weekStart, weekEnd);
    final int weekSets = setsBetween(state.workoutLogs, weekStart, weekEnd);
    final int weekPrs = prsBetween(state.workoutLogs, weekStart, today);
    final int activeDays = <int>{
      for (int i = 0; i < 7; i++)
        if (_isTrained(state, dateKeyOf(weekStart.add(Duration(days: i))))) i,
    }.length;
    final int streak = streakDays(state.workoutLogs, state.dayMarks, today);
    final Map<String, int> sets = setsByDate(state.workoutLogs);

    WorkoutDay? focus;
    if (todayLog != null) {
      for (final WorkoutDay day in days) {
        if (day.id == todayLog.dayId) focus = day;
      }
    }
    if (focus == null && days.isNotEmpty) {
      // The routine is the same source Train opens; only fall back to the
      // rotation when today has no planned day (or the plan is empty).
      final String? slot = state.routine.slotAt(today.weekday - 1);
      if (slot != null && slot != Routine.rest) {
        for (final WorkoutDay day in days) {
          if (day.id == slot) focus = day;
        }
      }
      focus ??= days[activeDays % days.length];
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 32),
      child: CenteredBody(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Header(
              date: today,
              streak: streak,
              onTap: () => _openProgress(context),
            ),
            const SizedBox(height: 14),
            _HeroCard(
              day: focus,
              logged: todayLog,
              onStart: onOpenTrain,
            ),
            const SizedBox(height: 16),
            GymCard(
              radius: 22,
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
              child: WeekStrip(weekStart: weekStart, today: today),
            ),
            const SizedBox(height: 14),
            _WeekCard(
              volume: fromKg(weekVolume, unit),
              unit: unit,
              sets: weekSets,
              prs: weekPrs,
              activeDays: activeDays,
              goal: state.settings.weeklyGoal,
            ),
            const SizedBox(height: 22),
            _ActivityCard(
              state: state,
              sets: sets,
              tone: tone,
              onTone: (String next) =>
                  state.saveSettings(state.settings.copyWith(heatTone: next)),
              onSeeAll: () => _openProgress(context),
            ),
            const SizedBox(height: 14),
            Text(
              '${days.length} TRAINING DAY${days.length == 1 ? '' : 'S'} IN YOUR SPLIT',
              textAlign: TextAlign.center,
              style: T.label(7.5, p.slateMuted, spacing: 1.2),
            ),
          ],
        ),
      ),
    );
  }

  static bool _isTrained(AppState state, String key) =>
      state.hasSessionOn(key) || state.dayMarkFor(key) == 'trained';

  /// The streak pill and "See all" open the same Progress page.
  void _openProgress(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => const ActivityScreen(),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.date,
    required this.streak,
    required this.onTap,
  });

  final DateTime date;
  final int streak;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('CONSISTENCY', style: T.label(8.5, p.slateMuted, spacing: 2)),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  weekdayFullDate(date),
                  maxLines: 1,
                  style: T.display(21, p.foreground, spacing: -0.6),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Semantics(
          button: true,
          label: 'Open progress. $streak day streak',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: const ValueKey<String>('streak-pill'),
              borderRadius: BorderRadius.circular(100),
              onTap: onTap,
              child: Ink(
                padding: const EdgeInsets.fromLTRB(11, 7, 8, 7),
                decoration: BoxDecoration(
                  color: p.subCard,
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.local_fire_department_rounded,
                      size: 16,
                      color: p.chartOrange,
                    ),
                    const SizedBox(width: 6),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text('$streak', style: T.number(13, p.foreground)),
                        const SizedBox(height: 1),
                        Text(
                          'DAY STREAK',
                          style: T.label(6.5, p.slateMuted, spacing: 0.7),
                        ),
                      ],
                    ),
                    const SizedBox(width: 3),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 13,
                      color: p.slateMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.day, required this.logged, required this.onStart});

  final WorkoutDay? day;
  final WorkoutLog? logged;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final WorkoutDay? entry = day;
    final List<Exercise> exercises =
        logged?.exercises ?? entry?.exercises ?? const <Exercise>[];
    final int sets = exercises.fold<int>(0, (int sum, Exercise e) => sum + e.sets);
    final String label = logged != null ? 'LOGGED TODAY' : "TODAY'S FOCUS";
    final String title = logged?.dayTitle ?? entry?.title ?? 'No Training Days';
    final String subtitle = exercises.isEmpty
        ? 'ADD EXERCISES TO THIS DAY'
        : '${exercises.length} EXERCISES · $sets SETS ${logged != null ? 'LOGGED' : 'READY'}';

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: p.border),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[p.card, p.primary.withValues(alpha: p.isDark ? 0.14 : 0.1)],
          ),
          boxShadow: softShadow,
        ),
        child: Stack(
          children: <Widget>[
            Positioned(
              left: -48,
              top: 28,
              child: Container(
                width: 168,
                height: 168,
                decoration: BoxDecoration(
                  color: p.primary.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              right: 26,
              top: -34,
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: p.secondary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              right: -4,
              top: 14,
              bottom: 66,
              child: Opacity(
                opacity: 0.55,
                child: Image.asset('assets/img/runner.png', fit: BoxFit.fitHeight),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      if (logged != null) ...<Widget>[
                        Container(
                          width: 15,
                          height: 15,
                          decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle),
                          child: Icon(Icons.check_rounded, size: 10, color: p.onPrimary),
                        ),
                        const SizedBox(width: 7),
                      ],
                      Text(label, style: T.label(9, p.slateMuted, spacing: 2)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(right: 76),
                    child: Text(
                      title.toUpperCase(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: T.display(27, p.foreground, spacing: -0.9),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(right: 64),
                    child: Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: T.label(8, p.slateSecondary, spacing: 1.1),
                    ),
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: 'Start Workout',
                    icon: Icons.play_arrow_rounded,
                    height: 52,
                    fontSize: 10.5,
                    onPressed: onStart,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({
    required this.volume,
    required this.unit,
    required this.sets,
    required this.prs,
    required this.activeDays,
    required this.goal,
  });

  final double volume;
  final String unit;
  final int sets;
  final int prs;
  final int activeDays;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final double progress = goal <= 0 ? 0 : activeDays / goal;
    // GymMane lays the three week numbers and a small goal ring on one row.
    return GymCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _WeekStat(label: 'Volume', value: compactNumber(volume), unit: unit),
                ),
                Expanded(child: _WeekStat(label: 'Sets', value: '$sets')),
                Expanded(child: _WeekStat(label: 'PRs', value: '$prs')),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Semantics(
            label: 'Days $activeDays of $goal this week',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                GoalRing(progress: progress, color: p.primary, size: 44),
                const SizedBox(height: 5),
                Text(
                  '$activeDays/$goal',
                  style: T.label(10.5, p.slateSecondary, spacing: 0.2),
                ),
                Text(
                  'DAYS',
                  style: T.label(6.5, p.slateMuted, spacing: 0.6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekStat extends StatelessWidget {
  const _WeekStat({required this.label, required this.value, this.unit = ''});

  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label.toUpperCase(),
          style: T.label(9.5, p.slateMuted, spacing: 0.9, weight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: T.number(23, p.foreground)),
              ),
            ),
            if (unit.isNotEmpty) ...<Widget>[
              const SizedBox(width: 3),
              Text(
                unit,
                style: T.label(11, p.slateSecondary, spacing: 0.2, weight: FontWeight.w600),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.state,
    required this.sets,
    required this.tone,
    required this.onTone,
    required this.onSeeAll,
  });

  final AppState state;
  final Map<String, int> sets;
  final String tone;
  final ValueChanged<String> onTone;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    int levelFor(DateTime day) {
      final String key = dateKeyOf(day);
      final int logged = activityLevel(sets[key] ?? 0);
      if (logged > 0) return logged;
      return state.dayMarkFor(key) == 'trained' ? 1 : 0;
    }

    return GymCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text('ACTIVITY', style: T.label(8.5, p.slateMuted, spacing: 2)),
              const Spacer(),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onSeeAll,
                child: Semantics(
                  button: true,
                  label: 'See all activity',
                  child: Container(
                    key: const ValueKey<String>('activity-see-all'),
                    height: 28,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: p.subCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: p.hairline),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text('SEE ALL', style: T.label(8, p.foreground, spacing: 1.1)),
                        const SizedBox(width: 4),
                        Icon(Icons.chevron_right_rounded, size: 13, color: p.slateMuted),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          YearHeatmap(
            levelFor: levelFor,
            tone: tone,
            onTapDay: (DateTime day) => showAppSheet<void>(
              context: context,
              builder: (BuildContext _) => DayStatusSheet(dateKey: dateKeyOf(day)),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Text('12 MONTHS', style: T.label(7, p.slateMuted, spacing: 0.8)),
              const Spacer(),
              HeatLegend(tone: tone),
            ],
          ),
          const SizedBox(height: 12),
          Container(height: 1, color: p.hairline),
          const SizedBox(height: 10),
          HeatTonePicker(tone: tone, onPick: onTone),
        ],
      ),
    );
  }
}
