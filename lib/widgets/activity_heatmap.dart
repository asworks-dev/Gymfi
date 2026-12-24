// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/heat_tone.dart';
import '../util/training_stats.dart';

/// GitHub-style activity grid: one column per week, Monday at the top.
///
/// [ActivityHeatmap] squeezes a short range into the available width.
/// [YearHeatmap] shows January → December at a fixed cell size and scrolls
/// horizontally, opening near today.
class ActivityHeatmap extends StatelessWidget {
  const ActivityHeatmap({
    super.key,
    required this.start,
    required this.weeks,
    required this.levelFor,
    required this.tone,
    this.onTapDay,
    this.showWeekdays = true,
    this.showMonths = true,
    this.cellSize,
  });

  /// Monday of the first column.
  final DateTime start;
  final int weeks;

  /// 0 = nothing logged, 1..4 = heat level.
  final int Function(DateTime day) levelFor;
  final String tone;
  final ValueChanged<DateTime>? onTapDay;
  final bool showWeekdays;
  final bool showMonths;

  /// Fixed cell edge; when null the grid fits the available width.
  final double? cellSize;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double gap = 3;
        final double side = showWeekdays ? 15 : 0;
        final double fitted =
            (constraints.maxWidth - side - gap * (weeks - 1)) / weeks;
        final double cell = cellSize ?? fitted.clamp(3.0, 16.0);
        return _Grid(
          start: start,
          weeks: weeks,
          cell: cell,
          gap: gap,
          side: side,
          levelFor: levelFor,
          tone: tone,
          onTapDay: onTapDay,
          showMonths: showMonths,
        );
      },
    );
  }
}

/// A whole calendar year, Monday-first, with every month label. Scrolls
/// horizontally and starts with today's month near the right edge.
class YearHeatmap extends StatefulWidget {
  const YearHeatmap({
    super.key,
    required this.levelFor,
    required this.tone,
    this.onTapDay,
    this.alignTo,
    this.cell = 12,
  });

  final int Function(DateTime day) levelFor;
  final String tone;
  final ValueChanged<DateTime>? onTapDay;

  /// The day whose column should be visible when the grid first appears.
  final DateTime? alignTo;
  final double cell;

  @override
  State<YearHeatmap> createState() => _YearHeatmapState();
}

class _YearHeatmapState extends State<YearHeatmap> {
  static const double _gap = 4;
  static const double _top = 15;
  static const double _side = 14;

  ScrollController? _controller;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final DateTime today = startOfDay(DateTime.now());
    final DateTime focus = startOfDay(widget.alignTo ?? today);
    final int year = focus.year;
    final DateTime first = DateTime(year, 1, 1);
    final DateTime last = DateTime(year, 12, 31);
    final DateTime gridStart = startOfWeek(first);
    final int weeks = (last.difference(gridStart).inDays ~/ 7) + 1;
    final double width = weeks * widget.cell + (weeks - 1) * _gap;
    final double height = _top + 7 * widget.cell + 6 * _gap;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: _side,
          child: Padding(
            padding: const EdgeInsets.only(top: _top),
            child: Column(
              children: <Widget>[
                for (int row = 0; row < 7; row++) ...<Widget>[
                  if (row > 0) const SizedBox(height: _gap),
                  SizedBox(
                    width: _side,
                    height: widget.cell,
                    child: Text(
                      _weekdayInitial(row),
                      style: T.label(7, p.slateMuted, spacing: 0),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              _controller ??= ScrollController(
                initialScrollOffset: _startOffset(
                  viewport: constraints.maxWidth,
                  width: width,
                  gridStart: gridStart,
                  focus: focus,
                ),
              );
              // Flutter's web default leaves the mouse out of drag devices, so
              // the year grid could not be dragged on desktop.
              return ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: <PointerDeviceKind>{
                    PointerDeviceKind.touch,
                    PointerDeviceKind.mouse,
                    PointerDeviceKind.stylus,
                    PointerDeviceKind.trackpad,
                  },
                ),
                child: SingleChildScrollView(
                  controller: _controller,
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox(
                    width: width,
                    height: height,
                    child: Stack(
                      children: <Widget>[
                        ..._monthLabels(p, gridStart, weeks, year),
                        for (int col = 0; col < weeks; col++)
                          for (int row = 0; row < 7; row++)
                            ..._cell(col, row, gridStart, today, first, last),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  double _startOffset({
    required double viewport,
    required double width,
    required DateTime gridStart,
    required DateTime focus,
  }) {
    final int col = startOfDay(focus).difference(gridStart).inDays ~/ 7;
    final double left = col * (widget.cell + _gap);
    final double max = math.max(0, width - viewport);
    return (left + widget.cell - viewport + 16).clamp(0.0, max);
  }

  Iterable<Widget> _cell(
    int col,
    int row,
    DateTime gridStart,
    DateTime today,
    DateTime first,
    DateTime last,
  ) sync* {
    final DateTime day = gridStart.add(Duration(days: col * 7 + row));
    if (day.isBefore(first) || day.isAfter(last)) return;
    final bool future = day.isAfter(today);
    final bool isToday = day == today;
    final AppColors p = context.palette;
    yield Positioned(
      left: col * (widget.cell + _gap),
      top: _top + row * (widget.cell + _gap),
      child: Semantics(
        button: !future,
        label: '${DateFormat('MMM d').format(day)}'
            '${isToday ? ', today' : ''}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: future || widget.onTapDay == null ? null : () => widget.onTapDay!(day),
          child: Container(
            width: widget.cell,
            height: widget.cell,
            decoration: BoxDecoration(
              color: heatCellColor(
                p,
                widget.tone,
                future ? 0 : widget.levelFor(day),
              ),
              borderRadius: BorderRadius.circular(2.5),
              border: isToday
                  ? Border.all(color: p.primary.withValues(alpha: 0.85), width: 1.2)
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  /// One label per month, pinned to the column that holds the 1st.
  List<Widget> _monthLabels(
    AppColors p,
    DateTime gridStart,
    int weeks,
    int year,
  ) {
    final List<Widget> labels = <Widget>[];
    final DateFormat format = DateFormat('MMM');
    for (int month = 1; month <= 12; month++) {
      final DateTime firstOfMonth = DateTime(year, month, 1);
      final int col = firstOfMonth.difference(gridStart).inDays ~/ 7;
      if (col < 0 || col >= weeks) continue;
      labels.add(
        Positioned(
          left: col * (widget.cell + _gap),
          top: 0,
          child: Text(
            format.format(firstOfMonth).toUpperCase(),
            style: T.label(7.5, p.slateMuted, spacing: 0.4),
          ),
        ),
      );
    }
    return labels;
  }

  /// All seven initials, Monday first, so every row is labelled.
  static const List<String> _weekdays = <String>['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  static String _weekdayInitial(int row) =>
      row >= 0 && row < _weekdays.length ? _weekdays[row] : '';
}

class _Grid extends StatelessWidget {
  const _Grid({
    required this.start,
    required this.weeks,
    required this.cell,
    required this.gap,
    required this.side,
    required this.levelFor,
    required this.tone,
    required this.onTapDay,
    required this.showMonths,
  });

  final DateTime start;
  final int weeks;
  final double cell;
  final double gap;
  final double side;
  final int Function(DateTime day) levelFor;
  final String tone;
  final ValueChanged<DateTime>? onTapDay;
  final bool showMonths;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final DateTime today = startOfDay(DateTime.now());
    const double top = 15;

    Widget box(DateTime day) {
      final bool future = day.isAfter(today);
      final int level = future ? 0 : levelFor(day);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: future || onTapDay == null ? null : () => onTapDay!(day),
        child: Container(
          width: cell,
          height: cell,
          decoration: BoxDecoration(
            color: future ? Colors.transparent : heatCellColor(p, tone, level),
            borderRadius: BorderRadius.circular(2.5),
            border: day == today
                ? Border.all(color: p.primary.withValues(alpha: 0.7), width: 1)
                : null,
          ),
        ),
      );
    }

    return SizedBox(
      width: side + weeks * cell + (weeks - 1) * gap,
      height: top + 7 * cell + 6 * gap,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          if (showMonths) ..._monthLabels(p, today),
          for (int col = 0; col < weeks; col++)
            Positioned(
              left: side + col * (cell + gap),
              top: top,
              child: Column(
                children: <Widget>[
                  for (int row = 0; row < 7; row++) ...<Widget>[
                    if (row > 0) SizedBox(height: gap),
                    box(start.add(Duration(days: col * 7 + row))),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Labels each column where a new month starts, and drops a label that would
  /// run into the previous one.
  List<Widget> _monthLabels(AppColors p, DateTime today) {
    final List<Widget> labels = <Widget>[];
    final DateFormat format = DateFormat('MMM');
    int lastMonth = -1;
    double lastLeft = -1000;
    for (int col = 0; col < weeks; col++) {
      final DateTime day = start.add(Duration(days: col * 7));
      if (day.isAfter(today)) break;
      if (day.month == lastMonth) continue;
      lastMonth = day.month;
      final double left = side + col * (cell + gap);
      if (left - lastLeft < 26) continue;
      lastLeft = left;
      labels.add(
        Positioned(
          left: left,
          top: 0,
          child: Text(
            format.format(day).toUpperCase(),
            style: T.label(7.5, p.slateMuted, spacing: 0.4),
          ),
        ),
      );
    }
    return labels;
  }
}

/// Small LESS → MORE ramp used under the grids.
class HeatLegend extends StatelessWidget {
  const HeatLegend({super.key, required this.tone, this.size = 9});

  final String tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text('LESS', style: T.label(7, p.slateMuted, spacing: 0.6)),
        const SizedBox(width: 6),
        for (int level = 0; level <= 4; level++) ...<Widget>[
          if (level > 0) const SizedBox(width: 3),
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: heatCellColor(p, tone, level),
              borderRadius: BorderRadius.circular(2.5),
            ),
          ),
        ],
        const SizedBox(width: 6),
        Text('MORE', style: T.label(7, p.slateMuted, spacing: 0.6)),
      ],
    );
  }
}

/// Convenience for the grids: `start` is the Monday [weeks] weeks back.
DateTime heatmapStart({required int weeks}) {
  final DateTime monday = startOfWeek(DateTime.now());
  return monday.subtract(Duration(days: (weeks - 1) * 7));
}
