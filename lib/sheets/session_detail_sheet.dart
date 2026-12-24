// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/food_entry.dart';
import '../models/workout.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';

class SessionDetailSheet extends StatelessWidget {
  const SessionDetailSheet({super.key, required this.log});

  final WorkoutLog log;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    final MacroTotals totals = state.totalsForDateKey(log.date);

    return SheetFrame(
      title: log.dayTitle,
      subtitle: weekdayDayMonth(parseDateKey(log.date)),
      onClose: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: p.chartOrange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: p.chartOrange.withValues(alpha: 0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'CALORIES CONSUMED',
                        style: T.label(8, p.chartOrange, spacing: 1.4),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: <Widget>[
                          Text(
                            '${totals.calories.round()}',
                            style: T.number(24, p.foreground),
                          ),
                          const SizedBox(width: 4),
                          Text('kcal', style: T.body(11, p.slateMuted)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: p.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: p.primary.withValues(alpha: 0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('PROTEIN HIT', style: T.label(8, p.primary, spacing: 1.4)),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: <Widget>[
                          Text(
                            '${totals.protein.round()}',
                            style: T.number(24, p.foreground),
                          ),
                          const SizedBox(width: 4),
                          Text('g', style: T.body(11, p.slateMuted)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 26),
          const SectionLabel('Exercises performed', spacing: 2),
          const SizedBox(height: 14),
          if (log.exercises.isEmpty)
            EmptyState(
              icon: Icons.fitness_center_rounded,
              text: 'No exercise snapshot available',
              padding: const EdgeInsets.symmetric(vertical: 34),
            )
          else
            for (final Exercise exercise in log.exercises) ...<Widget>[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: p.isDark ? p.subCard : Colors.white,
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
                            exercise.name.toUpperCase(),
                            style: T.title(12.5, p.foreground),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${exercise.sets} SETS × ${exercise.reps} REPS',
                            style: T.label(8, p.slateMuted, spacing: 1.1),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          exercise.weight == exercise.weight.roundToDouble()
                              ? exercise.weight.toInt().toString()
                              : exercise.weight.toString(),
                          style: T.number(19, p.primary),
                        ),
                        Text(
                          exercise.unit.toUpperCase(),
                          style: T.label(7, p.slateMuted, spacing: 0.8),
                        ),
                      ],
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
