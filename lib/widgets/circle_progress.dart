// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// Animated ring used on the Fuel dashboard
/// (`current / target` with a 1 s ease-out sweep).
class CircleProgress extends StatelessWidget {
  const CircleProgress({
    super.key,
    required this.current,
    required this.target,
    required this.label,
    required this.color,
    required this.unit,
    this.size = 96,
  });

  final double current;
  final double target;
  final String label;
  final Color color;
  final String unit;
  final double size;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final double percentage =
        target <= 0 ? 0 : math.min((current / target) * 100, 100) / 100;
    final Color track = p.isDark ? const Color(0xFF1F2937) : const Color(0xFFF1F5F9);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: percentage),
          duration: const Duration(milliseconds: 950),
          curve: Curves.easeOutCubic,
          builder: (BuildContext context, double value, Widget? _) {
            return SizedBox(
              width: size,
              height: size,
              child: CustomPaint(
                painter: _RingPainter(progress: value, color: color, track: track),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        current.round().toString(),
                        style: T.number(size * 0.1667, p.foreground),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        unit.toUpperCase(),
                        style: T.label(8, p.slateMuted, spacing: 0.8),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Text(label.toUpperCase(), style: T.label(9, p.slateSecondary, spacing: 1.4)),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${current.round()} / ${target.round()}$unit',
              style: T.label(8, p.slateMuted, spacing: 0.5),
            ),
          ),
        ),
      ],
    );
  }
}

/// A bare progress ring with no text, for inline use beside numbers.
class GoalRing extends StatelessWidget {
  const GoalRing({
    super.key,
    required this.progress,
    required this.color,
    this.size = 44,
  });

  final double progress;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Color track = p.isDark ? const Color(0xFF1F2937) : const Color(0xFFF1F5F9);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(
          progress: progress.clamp(0.0, 1.0),
          color: color,
          track: track,
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.progress, required this.color, required this.track});

  final double progress;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final double stroke = size.width * 0.078;
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (size.width - stroke) / 2;

    final Paint trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;
    final Paint ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0, 1),
      false,
      ring,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.track != track;
}
