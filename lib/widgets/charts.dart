// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

// -----------------------------------------------------------------------------
// Weight chart
// -----------------------------------------------------------------------------

class WeightPoint {
  const WeightPoint({
    required this.dateKey,
    required this.label,
    required this.weight,
    required this.hasPhotos,
    required this.isPlaceholder,
    required this.photoCount,
  });

  final String dateKey;
  final String label;
  final double? weight;
  final bool hasPhotos;
  final bool isPlaceholder;
  final int photoCount;
}

class WeightChart extends StatelessWidget {
  const WeightChart({
    super.key,
    required this.points,
    required this.unit,
    required this.onTapPoint,
  });

  final List<WeightPoint> points;
  final String unit;
  final ValueChanged<WeightPoint> onTapPoint;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final List<WeightPoint> visible =
        points.where((WeightPoint point) => point.weight != null).toList(growable: false);
    if (visible.isEmpty) {
      return const SizedBox(height: 220);
    }

    final List<double> values =
        visible.map((WeightPoint point) => point.weight!).toList(growable: false);
    final double dataMin = values.reduce((double a, double b) => a < b ? a : b);
    final double dataMax = values.reduce((double a, double b) => a > b ? a : b);
    final double minY = dataMin - 5;
    final double maxY = dataMax + 5;
    final List<FlSpot> spots = <FlSpot>[
      for (int i = 0; i < visible.length; i++)
        FlSpot(i.toDouble(), visible[i].weight!),
    ];
    return _ChartFrame(
      labels: visible.map((WeightPoint point) => point.label).toList(growable: false),
      child: LineChart(
        LineChartData(
          minX: -0.35,
          maxX: visible.length - 0.65,
          minY: minY,
          maxY: maxY,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: (maxY - minY) / 3,
            getDrawingHorizontalLine: (double value) => FlLine(
              color: p.foreground.withValues(alpha: 0.06),
              strokeWidth: 1,
              dashArray: const <int>[3, 4],
            ),
          ),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
          ),
          borderData: FlBorderData(show: false),
          lineTouchData: LineTouchData(
            handleBuiltInTouches: true,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (LineBarSpot spot) =>
                  p.isDark ? const Color(0xFF101010) : Colors.white,
              tooltipBorder: BorderSide(color: p.hairline),
              tooltipBorderRadius: BorderRadius.circular(14),
              tooltipPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItems: (List<LineBarSpot> touched) {
                return touched.map((LineBarSpot spot) {
                  final WeightPoint point = visible[spot.spotIndex];
                  return LineTooltipItem(
                    '${point.label}  •  ${point.weight!.toStringAsFixed(1)} $unit',
                    T.label(8.5, p.foreground, spacing: 0.8),
                  );
                }).toList(growable: false);
              },
            ),
            touchCallback: (FlTouchEvent event, LineTouchResponse? response) {
              if (event is! FlTapUpEvent) return;
              final List<LineBarSpot>? barSpots = response?.lineBarSpots;
              if (barSpots == null || barSpots.isEmpty) return;
              final int index = barSpots.first.spotIndex;
              if (index >= 0 && index < visible.length) {
                onTapPoint(visible[index]);
              }
            },
          ),
          lineBarsData: <LineChartBarData>[
            LineChartBarData(
              spots: spots,
              isCurved: true,
              curveSmoothness: 0.25,
              barWidth: 4,
              isStrokeCapRound: true,
              color: p.chartBlue,
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    p.chartBlue.withValues(alpha: 0.1),
                    p.chartBlue.withValues(alpha: 0),
                  ],
                  stops: const <double>[0.05, 0.95],
                ),
              ),
              dotData: FlDotData(
                show: true,
                getDotPainter: (FlSpot spot, double percent, LineChartBarData bar, int index) {
                  final WeightPoint point = visible[index];
                  return FlDotCirclePainter(
                    radius: point.isPlaceholder ? 3 : (point.hasPhotos ? 7 : 4),
                    color: point.isPlaceholder
                        ? p.chartBlue.withValues(alpha: 0.4)
                        : p.chartBlue,
                    strokeWidth: point.hasPhotos ? 3 : 0,
                    strokeColor: p.chartBlue.withValues(alpha: 0.15),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chart canvas plus a date row drawn outside fl_chart. fl_chart's bottom
/// titles are painted below the plot and clipped by the card; owning the row
/// keeps the labels visible and evenly spaced at every width.
class _ChartFrame extends StatelessWidget {
  const _ChartFrame({required this.labels, required this.child});

  final List<String> labels;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    // Ten 10 px dates do not fit a phone width; long series keep every other
    // date in its own slot so labels stay centred under their points.
    final int step = labels.length > 6 ? 2 : 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(height: 236, child: child),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: <Widget>[
              for (int index = 0; index < labels.length; index++)
                Expanded(
                  child: index % step == 0
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              labels[index].toUpperCase(),
                              style: T.label(
                                10,
                                p.slateMuted,
                                spacing: 0.4,
                                weight: FontWeight.w800,
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Seven day performance chart (calories + protein areas, workout step line)
// -----------------------------------------------------------------------------

class DayPoint {
  const DayPoint({
    required this.dateKey,
    required this.label,
    required this.calories,
    required this.protein,
    required this.workout,
    required this.workoutName,
  });

  final String dateKey;
  final String label;
  final double calories;
  final double protein;

  /// 100 when a session was logged that day, 0 otherwise (web app behaviour).
  final double workout;
  final String workoutName;
}

class SevenDayChart extends StatelessWidget {
  const SevenDayChart({
    super.key,
    required this.points,
    required this.calorieTarget,
    required this.onTapDay,
  });

  final List<DayPoint> points;
  final double calorieTarget;
  final ValueChanged<int> onTapDay;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    if (points.isEmpty) return const SizedBox(height: 220);

    double highest = calorieTarget;
    for (final DayPoint point in points) {
      if (point.calories > highest) highest = point.calories;
    }
    final double maxY = (highest * 1.15).clamp(200, 100000);

    List<FlSpot> series(double Function(DayPoint) value) => <FlSpot>[
          for (int i = 0; i < points.length; i++) FlSpot(i.toDouble(), value(points[i])),
        ];

    return _ChartFrame(
      labels: points.map((DayPoint point) => point.label).toList(growable: false),
      child: LineChart(
        LineChartData(
          minX: -0.35,
          maxX: points.length - 0.65,
          minY: 0,
          maxY: maxY,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: maxY / 3,
            getDrawingHorizontalLine: (double value) => FlLine(
              color: p.foreground.withValues(alpha: 0.06),
              strokeWidth: 1,
              dashArray: const <int>[3, 4],
            ),
          ),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
          ),
          borderData: FlBorderData(show: false),
          extraLinesData: ExtraLinesData(
            horizontalLines: <HorizontalLine>[
              HorizontalLine(
                y: calorieTarget,
                color: p.chartOrange.withValues(alpha: 0.35),
                strokeWidth: 1,
                dashArray: const <int>[4, 4],
              ),
            ],
          ),
          lineTouchData: LineTouchData(
            handleBuiltInTouches: true,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (LineBarSpot spot) =>
                  p.isDark ? const Color(0xFF101010) : Colors.white,
              tooltipBorder: BorderSide(color: p.hairline),
              tooltipBorderRadius: BorderRadius.circular(14),
              tooltipPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItems: (List<LineBarSpot> touched) {
                return touched.map((LineBarSpot spot) {
                  final DayPoint point = points[spot.spotIndex];
                  final String label = switch (spot.barIndex) {
                    0 => '${point.label}  •  ${point.calories.round()} kcal',
                    1 => '${point.label}  •  ${point.protein.round()}g protein',
                    _ => '${point.label}  •  ${point.workoutName}',
                  };
                  return LineTooltipItem(label, T.label(8.5, p.foreground, spacing: 0.8));
                }).toList(growable: false);
              },
            ),
            touchCallback: (FlTouchEvent event, LineTouchResponse? response) {
              if (event is! FlTapUpEvent) return;
              final List<LineBarSpot>? barSpots = response?.lineBarSpots;
              if (barSpots == null || barSpots.isEmpty) return;
              onTapDay(barSpots.first.spotIndex);
            },
          ),
          lineBarsData: <LineChartBarData>[
            LineChartBarData(
              spots: series((DayPoint point) => point.calories),
              isCurved: true,
              curveSmoothness: 0.25,
              barWidth: 3,
              isStrokeCapRound: true,
              color: p.chartOrange,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    p.chartOrange.withValues(alpha: 0.12),
                    p.chartOrange.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
            LineChartBarData(
              spots: series((DayPoint point) => point.protein),
              isCurved: true,
              curveSmoothness: 0.25,
              barWidth: 3,
              isStrokeCapRound: true,
              color: p.chartBlue,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    p.chartBlue.withValues(alpha: 0.1),
                    p.chartBlue.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
            LineChartBarData(
              spots: series((DayPoint point) => point.workout),
              isStepLineChart: true,
              barWidth: 4,
              color: p.chartGreen,
              dotData: FlDotData(
                show: true,
                getDotPainter: (FlSpot spot, double percent, LineChartBarData bar, int index) {
                  return FlDotCirclePainter(
                    radius: spot.y > 0 ? 6 : 2,
                    color: spot.y > 0
                        ? p.chartGreen
                        : p.chartGreen.withValues(alpha: 0.35),
                    strokeWidth: 0,
                    strokeColor: Colors.transparent,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
