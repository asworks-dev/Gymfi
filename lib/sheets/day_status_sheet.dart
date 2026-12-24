// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/workout.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../widgets/app_sheet.dart';
import 'session_detail_sheet.dart';

/// Marks what actually happened on a day: a session that was never logged, or
/// one of the reasons training did not happen.
class DayStatusSheet extends StatelessWidget {
  const DayStatusSheet({super.key, required this.dateKey});

  final String dateKey;

  static const List<(String, String, IconData)> options = <(String, String, IconData)>[
    ('trained', 'I trained, did not log it', Icons.check_circle_outline_rounded),
    ('skip', 'Skip this day', Icons.remove_circle_outline_rounded),
    ('sick', 'Sick', Icons.thermostat_rounded),
    ('travel', 'Travel', Icons.flight_takeoff_rounded),
    ('injury', 'Injury', Icons.healing_rounded),
    ('rest', 'Rest day', Icons.bedtime_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;
    final DateTime date = parseDateKey(dateKey);
    final String? mark = state.dayMarkFor(dateKey);
    final WorkoutLog? log = state.workoutLogForDateKey(dateKey);

    return SheetFrame(
      title: weekdayDayMonth(date),
      subtitle: 'Tap the same option again to clear it',
      onClose: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (log != null) ...<Widget>[
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => showAppSheet<void>(
                  context: context,
                  builder: (BuildContext _) => SessionDetailSheet(log: log),
                ),
                child: Ink(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: p.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: p.primary.withValues(alpha: 0.22)),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.check_circle_rounded, size: 20, color: p.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text('SESSION LOGGED', style: T.label(8, p.primary, spacing: 1.4)),
                            const SizedBox(height: 4),
                            Text(log.dayTitle.toUpperCase(), style: T.title(13, p.foreground)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: p.primary),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          for (final (String value, String label, IconData icon) in options) ...<Widget>[
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: ValueKey<String>('day-mark-$value'),
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  state.setDayMark(dateKey, value);
                  Navigator.of(context).pop();
                },
                child: Ink(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                  decoration: BoxDecoration(
                    color: mark == value
                        ? p.primary.withValues(alpha: 0.1)
                        : p.isDark
                            ? p.subCard
                            : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: mark == value ? p.primary : p.hairline,
                      width: mark == value ? 1.6 : 1,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        icon,
                        size: 19,
                        color: mark == value ? p.primary : p.slateSecondary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          label.toUpperCase(),
                          style: T.label(
                            9.5,
                            mark == value ? p.primary : p.foreground,
                            spacing: 1.1,
                          ),
                        ),
                      ),
                      if (mark == value)
                        Icon(Icons.check_rounded, size: 17, color: p.primary),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}
