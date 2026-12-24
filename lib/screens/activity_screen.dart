// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.
// Contains parts adapted from GymMane 2.7.0 (Copyright (C) 2026 InlitX,
// GPL-3.0-only with its section 7(b) attribution term). See CREDITS.md.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/weight_entry.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/heat_tone.dart';
import '../util/muscles.dart';
import '../util/training_stats.dart';
import '../util/units.dart';
import '../widgets/activity_heatmap.dart';
import '../widgets/app_sheet.dart';
import '../widgets/body_map.dart';
import '../widgets/common.dart';
import '../sheets/day_status_sheet.dart';
import 'history_screen.dart';
import 'report_screen.dart';
import '../sheets/share_sheet.dart';

/// The "See all" destination behind the activity grid: compact numbers, a year
/// of consistency, the muscle map and the sets-per-muscle breakdown. The heat
/// colour moved to the Consistency page, so this header now holds the share,
/// history and report actions.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  int _days = 7;
  String? _focus;
  bool _listOpen = false;

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;
    final DateTime now = DateTime.now();
    final String unit = state.settings.unit;
    final String tone = state.settings.heatTone;
    final Map<String, int> sets = setsByDate(state.workoutLogs);

    final DateTime monthStart = startOfDay(now).subtract(const Duration(days: 29));
    final double volume30 = volumeKgBetween(state.workoutLogs, monthStart, now);
    final double totalVolume = volumeKgBetween(
      state.workoutLogs,
      DateTime(2000),
      now,
    );
    final int totalSets = setsBetween(state.workoutLogs, DateTime(2000), now);
    final int minutes = totalSets * kMinutesPerSet;

    WeightEntry? latest;
    for (final WeightEntry entry in state.weightEntries) {
      if (latest == null || entry.date.compareTo(latest.date) > 0) latest = entry;
    }

    final Map<String, double> muscleSets = muscleSetsBetween(
      state.workoutLogs,
      startOfDay(now).subtract(Duration(days: _days - 1)),
      now,
    );
    final Map<String, double> targets = muscleTargets(state.workoutSplit, _days);
    final Map<String, double> heat = <String, double>{
      for (final Muscle muscle in kMuscles)
        muscle.id: (targets[muscle.id] ?? 0) <= 0
            ? 0
            : ((muscleSets[muscle.id] ?? 0) / targets[muscle.id]!).clamp(0.0, 1.0),
    };
    final List<Muscle> ordered = kMuscles.toList()
      ..sort((Muscle a, Muscle b) =>
          (muscleSets[b.id] ?? 0).compareTo(muscleSets[a.id] ?? 0));
    final int goals = kMuscles
        .where((Muscle muscle) =>
            (targets[muscle.id] ?? 0) > 0 && (muscleSets[muscle.id] ?? 0) > 0)
        .length;
    final int goalsMet = kMuscles.where((Muscle muscle) {
      final double target = targets[muscle.id] ?? 0;
      return target > 0 && (muscleSets[muscle.id] ?? 0) >= target - 0.01;
    }).length;
    final int activeMuscles = kMuscles
        .where((Muscle muscle) => (muscleSets[muscle.id] ?? 0) > 0)
        .length;

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: CenteredBody(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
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
                          Text('PROGRESS', style: T.display(20, p.foreground, spacing: -0.6)),
                          const SizedBox(height: 3),
                          Text(
                            'CONSISTENCY · VOLUME · MUSCLES',
                            style: T.label(7.5, p.slateMuted, spacing: 1.3),
                          ),
                        ],
                      ),
                    ),
                    RoundIconButton(
                      key: const ValueKey<String>('progress-share'),
                      icon: Icons.ios_share_rounded,
                      tooltip: 'Share',
                      onTap: () => showShareSheet(context),
                      size: 34,
                      iconSize: 17,
                      radius: 12,
                    ),
                    const SizedBox(width: 4),
                    RoundIconButton(
                      key: const ValueKey<String>('progress-history'),
                      icon: Icons.history_rounded,
                      tooltip: 'History',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext _) => const HistoryScreen(),
                        ),
                      ),
                      size: 34,
                      iconSize: 17,
                      radius: 12,
                    ),
                    const SizedBox(width: 4),
                    RoundIconButton(
                      key: const ValueKey<String>('progress-report'),
                      icon: Icons.description_outlined,
                      tooltip: 'Report',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext _) => const ReportScreen(),
                        ),
                      ),
                      size: 34,
                      iconSize: 17,
                      radius: 12,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Expanded(
                              child: _Tile(
                                label: 'Volume · 30 days',
                                value: compactNumber(fromKg(volume30, unit)),
                                unit: unit,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _Tile(
                                label: 'Body weight',
                                value: latest == null
                                    ? '—'
                                    : trimNumber(fromKg(toKg(latest.weight, latest.unit), unit)),
                                unit: latest == null ? '' : unit,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      GymCard(
                        key: const ValueKey<String>('progress-activity'),
                        radius: 20,
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text('ACTIVITY',
                                style: T.label(8.5, p.slateMuted, spacing: 2)),
                            const SizedBox(height: 8),
                            YearHeatmap(
                              levelFor: (DateTime day) {
                                final String key = dateKeyOf(day);
                                final int logged = activityLevel(sets[key] ?? 0);
                                if (logged > 0) return logged;
                                return state.dayMarkFor(key) == 'trained' ? 1 : 0;
                              },
                              tone: tone,
                              onTapDay: (DateTime day) => showAppSheet<void>(
                                context: context,
                                builder: (BuildContext _) =>
                                    DayStatusSheet(dateKey: dateKeyOf(day)),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: <Widget>[
                                Text('12 MONTHS',
                                    style: T.label(7, p.slateMuted, spacing: 0.8)),
                                const Spacer(),
                                HeatLegend(tone: tone),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(height: 1, color: p.hairline),
                            const SizedBox(height: 10),
                            Row(
                              children: <Widget>[
                                Icon(Icons.local_fire_department_rounded,
                                    size: 14, color: p.chartOrange),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${streakDays(state.workoutLogs, state.dayMarks, now)} DAY STREAK',
                                    style: T.label(8, p.foreground, spacing: 1.1),
                                  ),
                                ),
                                Text(
                                  'GOAL ${state.settings.weeklyGoal} / WEEK',
                                  style: T.label(8, p.slateMuted, spacing: 1.1),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Expanded(
                              child: _Tile(
                                label: 'Sessions',
                                value: '${state.workoutLogs.length}',
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _Tile(label: 'Sets', value: '$totalSets'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Expanded(
                              child: _Tile(
                                label: 'Time · est.',
                                value: minutesLabel(minutes),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _Tile(
                                label: 'Lifted',
                                value: compactNumber(fromKg(totalVolume, unit)),
                                unit: unit,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      GymCard(
                        radius: 20,
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text('MUSCLE MAP',
                                      style: T.label(8.5, p.slateMuted, spacing: 2)),
                                ),
                                _RangeChip(
                                  label: 'Week',
                                  selected: _days == 7,
                                  onTap: () => setState(() {
                                    _days = 7;
                                    _focus = null;
                                  }),
                                ),
                                const SizedBox(width: 6),
                                _RangeChip(
                                  label: '30 days',
                                  selected: _days == 30,
                                  onTap: () => setState(() {
                                    _days = 30;
                                    _focus = null;
                                  }),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 290),
                                child: BodyHeatMap(
                                  sex: state.settings.sex,
                                  tone: tone,
                                  intensity: heat,
                                  focus: _focus,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: HeatLegend(tone: tone),
                            ),
                            if (activeMuscles == 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  'LOG A SESSION TO PAINT THE MAP.',
                                  style: T.label(8, p.slateMuted, spacing: 1.2),
                                ),
                              )
                            else
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  _focus == null
                                      ? 'TAP A MUSCLE BELOW TO ISOLATE IT.'
                                      : '${muscleById(_focus!)?.label.toUpperCase() ?? ''} SELECTED',
                                  style: T.label(8, p.slateMuted, spacing: 1.1),
                                ),
                              ),
                            const SizedBox(height: 6),
                            Container(height: 1, color: p.hairline),
                            InkWell(
                              key: const ValueKey<String>('muscle-sets-toggle'),
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => setState(() => _listOpen = !_listOpen),
                              child: SizedBox(
                                height: 48,
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: <Widget>[
                                          Text(
                                            'SETS PER MUSCLE',
                                            style: T.label(9, p.foreground, spacing: 1.2),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '$goalsMet OF $goals TRAINED MUSCLES AT TARGET'
                                            '${_days == 7 ? ' · WEEK' : ' · 30 DAYS'}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: T.label(7, p.slateMuted, spacing: 0.9),
                                          ),
                                        ],
                                      ),
                                    ),
                                    AnimatedRotation(
                                      turns: _listOpen ? 0.5 : 0,
                                      duration: const Duration(milliseconds: 200),
                                      curve: Curves.easeOut,
                                      child: Icon(Icons.expand_more_rounded,
                                          size: 18, color: p.slateMuted),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOut,
                              alignment: Alignment.topCenter,
                              child: !_listOpen
                                  ? const SizedBox(width: double.infinity)
                                  : Column(
                                      children: <Widget>[
                                        for (final Muscle muscle in ordered)
                                          _MuscleRow(
                                            muscle: muscle,
                                            sets: muscleSets[muscle.id] ?? 0,
                                            target: targets[muscle.id] ?? 0,
                                            heat: heat[muscle.id] ?? 0,
                                            tone: tone,
                                            selected: _focus == muscle.id,
                                            onTap: () => setState(
                                              () => _focus =
                                                  _focus == muscle.id ? null : muscle.id,
                                            ),
                                          ),
                                      ],
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ],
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

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value, this.unit = ''});

  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.label(9.5, p.slateMuted, spacing: 1, weight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Text(value, style: T.number(28, p.foreground)),
                if (unit.isNotEmpty) ...<Widget>[
                  const SizedBox(width: 5),
                  Text(
                    unit,
                    style: T.label(13, p.slateSecondary, spacing: 0.2, weight: FontWeight.w500),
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

class _RangeChip extends StatelessWidget {
  const _RangeChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? p.primary : p.subCard,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: selected ? p.primary : p.hairline),
        ),
        child: Text(
          label.toUpperCase(),
          style: T.label(7.5, selected ? p.onPrimary : p.slateMuted, spacing: 0.9),
        ),
      ),
    );
  }
}

class _MuscleRow extends StatelessWidget {
  const _MuscleRow({
    required this.muscle,
    required this.sets,
    required this.target,
    required this.heat,
    required this.tone,
    required this.selected,
    required this.onTap,
  });

  final Muscle muscle;
  final double sets;
  final double target;
  final double heat;
  final String tone;
  final bool selected;
  final VoidCallback onTap;

  static String _half(double value) =>
      value == value.roundToDouble() ? value.round().toString() : value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Color tint =
        sets > 0 ? heatCellColor(p, tone, (heat * 4).ceil().clamp(1, 4)) : p.hairline;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
        child: Row(
          children: <Widget>[
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                muscle.label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.label(
                  8.5,
                  selected ? p.primary : p.foreground,
                  spacing: 1,
                ),
              ),
            ),
            SizedBox(
              width: 52,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: LinearProgressIndicator(
                  value: target <= 0 ? 0 : (sets / target).clamp(0.0, 1.0),
                  minHeight: 5,
                  color: tint,
                  backgroundColor: p.hairline,
                ),
              ),
            ),
            SizedBox(
              width: 58,
              child: Text(
                '${_half(sets)} / ${_half(target)}',
                textAlign: TextAlign.right,
                style: T.label(7.5, p.slateMuted, spacing: 0.4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
