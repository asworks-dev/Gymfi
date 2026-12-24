// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The GymFi AI mark: one large four-point spark with a small second spark.
/// It replaces the old PNG glyph on the home card, the chat header and the
/// assistant avatar, and it is drawn so it stays sharp at every size.
class AiMark extends StatelessWidget {
  const AiMark({super.key, this.size = 22, this.color = Colors.white});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _SparkPainter(color)),
    );
  }
}

class _SparkPainter extends CustomPainter {
  const _SparkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double side = math.min(size.width, size.height);
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    _spark(
      canvas,
      paint,
      Offset(side * 0.43, side * 0.47),
      side * 0.40,
    );
    _spark(
      canvas,
      paint..color = color.withValues(alpha: 0.78),
      Offset(side * 0.80, side * 0.20),
      side * 0.16,
    );
  }

  /// A four-point star with concave sides: sharp tips at N/E/S/W and a narrow
  /// waist between them.
  void _spark(Canvas canvas, Paint paint, Offset center, double radius) {
    final double waist = radius * 0.13;
    final Path path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + waist,
        center.dy - waist,
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + waist,
        center.dy + waist,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - waist,
        center.dy + waist,
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - waist,
        center.dy - waist,
        center.dx,
        center.dy - radius,
      )
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_SparkPainter oldDelegate) => oldDelegate.color != color;
}
