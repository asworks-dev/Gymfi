// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/weight_entry.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/units.dart';
import 'stats_ui.dart';

/// A phase change drawn on the trend: where it starts on the line, and the
/// one-word goal for its label. The break sits on the first weigh-in of the
/// new phase, so the line itself stays continuous and honest.
class TrendPhaseMark {
  const TrendPhaseMark({required this.index, required this.label});

  /// Index into [WeightTrend.entries], oldest first.
  final int index;
  final String label;
}

/// The weight trend from the reference: a flat area line with sharp points.
/// Tapping a point selects it and slides the chart so the point sits in the
/// middle, with its date and weight above it.
class WeightTrend extends StatefulWidget {
  const WeightTrend({
    super.key,
    required this.entries,
    required this.unit,
    this.height = 150,
    this.onOpenDay,
    this.phaseMarks = const <TrendPhaseMark>[],
  });

  /// Oldest first, one entry per day.
  final List<WeightEntry> entries;
  final String unit;
  final double height;

  /// A dashed break and a small goal label where each later phase begins.
  final List<TrendPhaseMark> phaseMarks;

  /// Opens the day behind the selected point, where the weigh-in can be edited
  /// or removed. The tooltip shows a pencil when this is set.
  final ValueChanged<WeightEntry>? onOpenDay;

  @override
  State<WeightTrend> createState() => _WeightTrendState();
}

class _WeightTrendState extends State<WeightTrend> {
  static const double _pad = 16;
  static const double _minStep = 40;
  static const double _tooltipWidth = 150;

  final ScrollController _scroll = ScrollController();
  String? _selectedId;
  bool _openedAtLatest = false;

  @override
  void didUpdateWidget(WeightTrend oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new or edited weigh-in changes the line: drop the old pick and open on
    // the newest point again. A same-size list can still change when today's
    // value is replaced, so compare the values, not only the count.
    if (_signature(oldWidget.entries) != _signature(widget.entries)) {
      _selectedId = null;
      _openedAtLatest = false;
    }
  }

  static String _signature(List<WeightEntry> entries) => entries
      .map((WeightEntry entry) => '${entry.id}:${entry.date}:${entry.weight}')
      .join('|');

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  double _yOf(double value, double minY, double maxY) {
    final double top = 22;
    final double bottom = widget.height - 14;
    final double ratio = (value - minY) / (maxY - minY);
    return bottom - ratio * (bottom - top);
  }

  void _select(int index, double contentWidth, double step, double viewport) {
    final int count = widget.entries.length;
    if (index < 0 || index >= count) return;
    setState(() => _selectedId = widget.entries[index].id);
    final double x = count <= 1 ? contentWidth / 2 : _pad + index * step;
    final double maxScroll = math.max(0, contentWidth - viewport);
    final double target = (x - viewport / 2).clamp(0.0, maxScroll);
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final List<WeightEntry> entries = widget.entries;
    if (entries.isEmpty) return SizedBox(height: widget.height);

    final List<double> values = <double>[
      for (final WeightEntry entry in entries) fromKg(entry.weight, widget.unit),
    ];
    final double low = values.reduce(math.min);
    final double high = values.reduce(math.max);
    final double span = math.max(0.8, high - low);
    final double minY = low - span * 0.18;
    final double maxY = high + span * 0.18;
    final double change = values.last - values.first;
    final String direction = change == 0
        ? 'no change'
        : '${change < 0 ? 'down' : 'up'} '
              '${change.abs().toStringAsFixed(1)} ${widget.unit}';
    final String summary =
        'Weight trend with ${values.length} weigh-ins, '
        '${values.first.toStringAsFixed(1)} to '
        '${values.last.toStringAsFixed(1)} ${widget.unit}, $direction.';

    return Semantics(
      container: true,
      label: summary,
      child: SizedBox(
      key: const ValueKey<String>('weight-trend'),
      height: widget.height,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final int count = entries.length;
          final double viewport = constraints.maxWidth;
          final double step = count <= 1
              ? 0
              : math.max(_minStep, (viewport - _pad * 2) / (count - 1));
          final double contentWidth =
              count <= 1 ? viewport : math.max(viewport, _pad * 2 + (count - 1) * step);
          final List<double> xs = <double>[
            for (int i = 0; i < count; i++)
              count <= 1 ? contentWidth / 2 : _pad + i * step,
          ];
          final List<double> ys = <double>[
            for (final double value in values) _yOf(value, minY, maxY),
          ];
          final List<TrendPhaseMark> marks = <TrendPhaseMark>[
            for (final TrendPhaseMark mark in widget.phaseMarks)
              if (mark.index > 0 && mark.index < count) mark,
          ];
          _jumpToLatestOnce();

          final int selected = entries.indexWhere(
            (WeightEntry entry) => entry.id == _selectedId,
          );
          final double tooltipLeft = selected < 0
              ? 0
              : (xs[selected] - _tooltipWidth / 2)
                  .clamp(4.0, math.max(4.0, contentWidth - _tooltipWidth - 4));
          final bool tooltipAbove = selected >= 0 && ys[selected] > 74;

          return ScrollConfiguration(
            behavior: const _NoGlowScrollBehavior(),
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              physics: count <= 1
                  ? const NeverScrollableScrollPhysics()
                  : const ClampingScrollPhysics(),
              child: SizedBox(
                width: contentWidth,
                height: widget.height,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (TapUpDetails details) {
                          final int index = count <= 1
                              ? 0
                              : ((details.localPosition.dx - _pad) / step)
                                  .round()
                                  .clamp(0, count - 1);
                          _select(index, contentWidth, step, viewport);
                        },
                        child: CustomPaint(
                          painter: TrendLinePainter(
                            xs: xs,
                            ys: ys,
                            color: p.primary,
                            fill: p.primary.withValues(alpha: 0.12),
                            breaks: <int>[
                              for (final TrendPhaseMark mark in marks)
                                mark.index,
                            ],
                          ),
                        ),
                      ),
                    ),
                    for (final TrendPhaseMark mark in marks)
                      Positioned(
                        key: ValueKey<String>('trend-phase-${mark.index}'),
                        left: xs[mark.index] - 28,
                        top: 0,
                        width: 56,
                        child: IgnorePointer(
                          child: Semantics(
                            label: '${mark.label} phase starts here',
                            child: Text(
                              mark.label,
                              maxLines: 1,
                              textAlign: TextAlign.center,
                              style: T.label(
                                6.5,
                                p.slateSecondary,
                                spacing: 0.6,
                                weight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    for (int i = 0; i < count; i++)
                      Positioned(
                        left: xs[i] - 18,
                        top: ys[i] - 18,
                        width: 36,
                        height: 36,
                        child: Semantics(
                          button: true,
                          label:
                              '${shortDate(parseDateKey(entries[i].date))}, '
                              '${trimNumber(values[i])} ${widget.unit}',
                          child: GestureDetector(
                            key: ValueKey<String>('trend-point-$i'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _select(i, contentWidth, step, viewport),
                          ),
                        ),
                      ),
                    if (selected >= 0) ...<Widget>[
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOutCubic,
                        left: xs[selected],
                        top: ys[selected],
                        bottom: 14,
                        width: 1,
                        child: ColoredBox(color: p.primary.withValues(alpha: 0.22)),
                      ),
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOutCubic,
                        left: xs[selected] - 10,
                        top: ys[selected] - 10,
                        width: 20,
                        height: 20,
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey<String>('trend-ring-${entries[selected].id}'),
                          tween: Tween<double>(begin: 0.45, end: 1),
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          builder: (
                            BuildContext context,
                            double value,
                            Widget? child,
                          ) =>
                              Transform.scale(scale: value, child: child),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: p.primary.withValues(alpha: 0.16),
                              border: Border.all(color: p.primary, width: 2),
                            ),
                          ),
                        ),
                      ),
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOutCubic,
                        left: tooltipLeft,
                        top: tooltipAbove ? ys[selected] - 68 : ys[selected] + 16,
                        width: _tooltipWidth,
                        child: TweenAnimationBuilder<double>(
                          key: const ValueKey<String>('trend-tooltip'),
                          tween: Tween<double>(begin: 0, end: 1),
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          builder: (
                            BuildContext context,
                            double value,
                            Widget? child,
                          ) =>
                              Opacity(
                            opacity: value,
                            child: Transform.scale(
                              scale: 0.94 + 0.06 * value,
                              alignment: Alignment.bottomCenter,
                              child: child,
                            ),
                          ),
                          child: _TrendTooltip(
                            label: shortDate(parseDateKey(entries[selected].date))
                                .toUpperCase(),
                            value: '${trimNumber(values[selected])} ${widget.unit}',
                            onTap: widget.onOpenDay == null
                                ? null
                                : () => widget.onOpenDay!(entries[selected]),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
      ),
    );
  }

  /// A long series opens on the newest weigh-in, the same side the photo strip
  /// starts on.
  void _jumpToLatestOnce() {
    if (_openedAtLatest) return;
    _openedAtLatest = true;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted || !_scroll.hasClients) return;
      final double end = _scroll.position.maxScrollExtent;
      if (end > 0) _scroll.jumpTo(end);
    });
  }
}

class _TrendTooltip extends StatelessWidget {
  const _TrendTooltip({required this.label, required this.value, this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Widget card = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: statsSurface(p),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: statsLine(p)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: p.isDark ? 0.38 : 0.10),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.label(9, p.slateMuted, spacing: 0.8, weight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(value, style: T.number(15, p.foreground)),
              ],
            ),
          ),
          if (onTap != null) ...<Widget>[
            const SizedBox(width: 6),
            Icon(Icons.edit_rounded, size: 14, color: p.slateMuted),
          ],
        ],
      ),
    );
    if (onTap == null) return card;
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: 'Edit the weigh-in on $label',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: card,
      ),
    );
  }
}

/// Draws the trend polyline, its soft fill and the point dots. Shared with the
/// share card so a saved image matches the live chart.
class TrendLinePainter extends CustomPainter {
  const TrendLinePainter({
    required this.xs,
    required this.ys,
    required this.color,
    required this.fill,
    this.breaks = const <int>[],
  });

  final List<double> xs;
  final List<double> ys;
  final Color color;
  final Color fill;

  /// Point indexes where a new goal phase begins. A dashed vertical line is
  /// drawn through each, so the line keeps its shape while the break is clear.
  final List<int> breaks;

  @override
  void paint(Canvas canvas, Size size) {
    if (xs.isEmpty) return;
    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Path line = Path()..moveTo(xs.first, ys.first);
    for (int i = 1; i < xs.length; i++) {
      line.lineTo(xs[i], ys[i]);
    }
    if (xs.length > 1) {
      final Path area = Path.from(line)
        ..lineTo(xs.last, size.height)
        ..lineTo(xs.first, size.height)
        ..close();
      canvas.drawPath(area, Paint()..color = fill);
    }
    final Paint dash = Paint()
      ..color = color.withValues(alpha: 0.30)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    for (final int index in breaks) {
      if (index <= 0 || index >= xs.length) continue;
      final double x = xs[index];
      for (double y = 6; y < size.height - 2; y += 6) {
        canvas.drawLine(Offset(x, y), Offset(x, math.min(y + 3, size.height - 2)), dash);
      }
    }
    if (xs.length > 1) canvas.drawPath(line, stroke);
    final Paint dot = Paint()..color = color;
    for (int i = 0; i < xs.length; i++) {
      canvas.drawCircle(Offset(xs[i], ys[i]), 3.2, dot);
    }
  }

  @override
  bool shouldRepaint(TrendLinePainter old) =>
      old.xs != xs ||
      old.ys != ys ||
      old.color != color ||
      old.fill != fill ||
      old.breaks != breaks;
}

class _NoGlowScrollBehavior extends ScrollBehavior {
  const _NoGlowScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}
