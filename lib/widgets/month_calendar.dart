// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';

/// Monday-first month grid shared by the history page and the report range
/// picker. Marked days are filled; a start/end pair paints the range.
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    this.markedDays = const <int>{},
    this.start,
    this.end,
    this.onTapDay,
    this.cellHeight = 38,
  });

  final DateTime month;
  final Set<int> markedDays;
  final DateTime? start;
  final DateTime? end;
  final ValueChanged<DateTime>? onTapDay;
  final double cellHeight;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final DateTime today = DateTime.now();
    final DateTime first = DateTime(month.year, month.month);
    final int days = DateTime(month.year, month.month + 1, 0).day;
    final int lead = first.weekday - 1;
    final int rows = ((lead + days) / 7).ceil();

    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            for (int i = 0; i < 7; i++)
              Expanded(
                child: Text(
                  _initial(i + 1),
                  textAlign: TextAlign.center,
                  style: T.label(7.5, p.slateMuted, spacing: 0.4),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (int row = 0; row < rows; row++)
          Row(
            children: <Widget>[
              for (int col = 0; col < 7; col++)
                Expanded(
                  child: _day(context, row * 7 + col - lead + 1, days, today),
                ),
            ],
          ),
      ],
    );
  }

  Widget _day(BuildContext context, int number, int days, DateTime today) {
    final AppColors p = context.palette;
    if (number < 1 || number > days) return SizedBox(height: cellHeight);
    final DateTime date = DateTime(month.year, month.month, number);
    final bool marked = markedDays.contains(number);
    final bool isToday = isSameDay(date, today);
    final bool inRange = start != null &&
        end != null &&
        !date.isBefore(start!) &&
        !date.isAfter(end!);
    final bool isEdge = isSameDay(date, start ?? DateTime(1)) ||
        (end != null && isSameDay(date, end!));

    return Semantics(
      button: onTapDay != null,
      label: '${weekdayMonthDay(date)}${marked ? ', trained' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTapDay == null ? null : () => onTapDay!(date),
        child: Container(
        height: cellHeight,
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(
          color: inRange
              ? p.primary.withValues(alpha: 0.1)
              : marked
                  ? p.primary
                  : Colors.transparent,
          shape: BoxShape.circle,
          border: isEdge
              ? Border.all(color: p.primary, width: 1.6)
              : isToday && !marked && !inRange
                  ? Border.all(color: p.primary.withValues(alpha: 0.45))
                  : null,
        ),
        alignment: Alignment.center,
          child: Text(
            '$number',
            style: T.number(
              11,
              marked ? p.onPrimary : (inRange ? p.primary : p.slateSecondary),
            ),
          ),
        ),
      ),
    );
  }

  static String _initial(int weekday) => switch (weekday) {
        1 => 'M',
        2 => 'T',
        3 => 'W',
        4 => 'T',
        5 => 'F',
        6 => 'S',
        _ => 'S',
      };
}
