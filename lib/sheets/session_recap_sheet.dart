// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../models/workout.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/training_stats.dart';
import '../util/units.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';

Future<void> showSessionRecap(BuildContext context, WorkoutLog log) {
  return showAppSheet<void>(
    context: context,
    builder: (BuildContext _) => SessionRecapSheet(log: log),
  );
}

/// What the session added up to, shown the moment the day is logged.
class SessionRecapSheet extends StatelessWidget {
  const SessionRecapSheet({super.key, required this.log});

  final WorkoutLog log;

  int get _sets => sessionSets(log);

  double get _volume =>
      fromKg(sessionVolumeKg(log), _unit.isEmpty ? 'kg' : _unit);

  String get _unit {
    for (final Exercise exercise in log.exercises) {
      if (exercise.weight > 0) return unitLabel(exercise.unit).toUpperCase();
    }
    return '';
  }

  static String _trim(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toString();

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final String volume = _trim(_volume);

    return SheetFrame(
      title: 'Session recap',
      subtitle: weekdayDayMonth(parseDateKey(log.date)),
      onClose: () => Navigator.of(context).pop(),
      bodyPadding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
      footer: PrimaryButton(
        key: const ValueKey<String>('recap-done'),
        label: 'Done',
        icon: Icons.check_rounded,
        height: 54,
        fontSize: 10.5,
        onPressed: () => Navigator.of(context).pop(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
            decoration: BoxDecoration(
              color: p.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: p.primary.withValues(alpha: 0.28)),
            ),
            child: Column(
              children: <Widget>[
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: p.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.check_rounded, size: 30, color: p.onPrimary),
                ),
                const SizedBox(height: 12),
                Text(
                  'SESSION COMPLETE',
                  style: T.label(8.5, p.primary, spacing: 2),
                ),
                const SizedBox(height: 6),
                Text(
                  log.dayTitle.toUpperCase(),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.display(22, p.foreground, spacing: -0.5),
                ),
                const SizedBox(height: 6),
                Text(
                  'THE WORK IS IN THE BOOK · NICE JOB',
                  style: T.label(7, p.slateMuted, spacing: 1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _StatTile(
                  label: 'EXERCISES',
                  value: '${log.exercises.length}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: _StatTile(label: 'SETS', value: '$_sets')),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                  label: 'VOLUME',
                  value: _unit.isEmpty ? 'BW' : volume,
                  suffix: _unit,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const SectionLabel('What you did', spacing: 2),
          const SizedBox(height: 12),
          if (log.exercises.isEmpty)
            Text(
              'NO EXERCISES IN THIS SESSION',
              style: T.label(8, p.slateMuted, spacing: 1.2),
            )
          else
            for (final Exercise exercise in log.exercises) ...<Widget>[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: p.subCard,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: p.hairline),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.fitness_center_rounded, size: 15, color: p.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            exercise.name.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.title(11.5, p.foreground),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            exercise.performedSets.isNotEmpty
                                ? '${setsOf(exercise)} SETS · '
                                    '${exercise.performedSets.map((PerformedSet set) => '${_trim(set.weight)}×${set.reps}').join(' · ')}'
                                : '${exercise.sets} SETS × ${exercise.reps} ${_modeLabel(exercise)}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: T.label(7, p.slateMuted, spacing: 0.8),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      exercise.weight > 0
                          ? '${_trim(exercise.weight)} ${exercise.unit}'
                          : 'BODYWEIGHT',
                      style: T.label(
                        8,
                        exercise.weight > 0 ? p.primary : p.slateMuted,
                        spacing: 0.4,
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

  static String _modeLabel(Exercise exercise) => switch (exercise.mode) {
        'time' => 'SEC',
        'distance' => 'KM',
        _ => 'REPS',
      };
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value, this.suffix = ''});

  final String label;
  final String value;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      decoration: BoxDecoration(
        color: p.subCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: T.number(20, p.foreground)),
          ),
          const SizedBox(height: 4),
          Text(
            suffix.isEmpty ? label : '$label · $suffix',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.label(6.5, p.slateMuted, spacing: 0.9),
          ),
        ],
      ),
    );
  }
}
