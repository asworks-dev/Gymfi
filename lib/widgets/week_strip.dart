// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../sheets/day_status_sheet.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/training_stats.dart';
import '../widgets/app_sheet.dart';

/// One Monday→Sunday row of circles. Tapping a day opens its status sheet.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.weekStart,
    required this.today,
    this.cellSize = 34,
  });

  final DateTime weekStart;
  final DateTime today;
  final double cellSize;

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    return Row(
      children: <Widget>[
        for (int i = 0; i < 7; i++)
          Expanded(
            child: WeekDayCell(
              key: ValueKey<String>('consistency-day-$i'),
              date: weekStart.add(Duration(days: i)),
              today: today,
              state: state,
              cellSize: cellSize,
            ),
          ),
      ],
    );
  }
}

/// A single weekday letter plus its circle, painted from the stored logs and
/// day marks.
class WeekDayCell extends StatelessWidget {
  const WeekDayCell({
    super.key,
    required this.date,
    required this.today,
    required this.state,
    this.cellSize = 34,
  });

  final DateTime date;
  final DateTime today;
  final AppState state;
  final double cellSize;

  static IconData _markIcon(String mark) => switch (mark) {
        'skip' => Icons.remove_circle_outline_rounded,
        'sick' => Icons.thermostat_rounded,
        'travel' => Icons.flight_takeoff_rounded,
        'injury' => Icons.healing_rounded,
        _ => Icons.bedtime_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final String key = dateKeyOf(date);
    final bool logged = state.hasSessionOn(key);
    final String? mark = state.dayMarkFor(key);
    final bool trained = logged || mark == 'trained';
    final bool off = mark != null && mark != 'trained';
    final bool isToday = isSameDay(date, today);
    final bool future = startOfDay(date).isAfter(startOfDay(today));

    // The old fill (#0F0F0F on black, #F9FAFB on white) with a 7% border made
    // the empty circles almost invisible. These fills sit clearly above the
    // card in both themes and the border is a solid slate line.
    final Color idleFill = p.isDark ? const Color(0xFF232323) : const Color(0xFFF1F5F9);
    final Color idleBorder = p.isDark ? const Color(0x3DFFFFFF) : const Color(0xFFCBD5E1);
    final Color offFill = p.isDark
        ? const Color(0xFF2A2A2A)
        : p.slateSecondary.withValues(alpha: 0.1);

    final Color fill = trained ? p.primary : off ? offFill : idleFill;
    final Color borderColor = trained
        ? p.primary
        : isToday
            ? p.primary
            : idleBorder;

    return Semantics(
      button: true,
      label: '${weekdayName(date)}${trained ? ', trained' : off ? ', $mark' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showAppSheet<void>(
          context: context,
          builder: (BuildContext _) => DayStatusSheet(dateKey: key),
        ),
        child: Opacity(
          opacity: future && !trained && !off ? 0.5 : 1,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                weekdayShort(date).substring(0, 1).toUpperCase(),
                style: T.label(
                  9,
                  isToday ? p.foreground : p.slateSecondary,
                  spacing: 0.6,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: cellSize,
                height: cellSize,
                decoration: BoxDecoration(
                  color: fill,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: borderColor,
                    width: isToday && !trained ? 2 : 1.4,
                  ),
                ),
                child: Center(
                  child: trained
                      ? Icon(Icons.check_rounded, size: cellSize * 0.47, color: p.onPrimary)
                      : off
                          ? Icon(_markIcon(mark), size: cellSize * 0.44, color: p.slateSecondary)
                          : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
