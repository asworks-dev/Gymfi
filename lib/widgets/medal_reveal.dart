// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../strength/ranking.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'tier_medal.dart';
import 'tier_style.dart';

/// The award card shown when a muscle or the whole body reaches a new tier.
///
/// The medal spins in from the side, pops with a small overshoot, and two rings
/// with a burst of rays spread behind it. The card fades before the controller
/// ends, so the page is clear again on its own.
///
/// This is a rare moment: it plays once per rank-up, never on a normal tap.
class MedalReveal extends StatelessWidget {
  const MedalReveal({
    super.key,
    required this.animation,
    required this.placement,
    required this.subject,
    required this.reduceMotion,
  });

  final Animation<double> animation;
  final TierPlacement? placement;

  /// 'CHEST', 'OVERALL', and so on.
  final String subject;

  /// True when the system asks for less motion: the medal just fades in.
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final TierPlacement? value = placement;
    if (value == null) return const SizedBox.shrink();
    final AppColors p = context.palette;
    final Color tint = tierColor(value.tier.id);

    return AnimatedBuilder(
      animation: animation,
      builder: (BuildContext context, Widget? _) {
        final double t = animation.value;
        if (t <= 0 || t >= 1) return const SizedBox.shrink();
        final double enter = (t / 0.16).clamp(0.0, 1.0);
        final double leave = t > 0.9 ? ((1 - t) / 0.1).clamp(0.0, 1.0) : 1.0;
        final double burst = (t / 0.55).clamp(0.0, 1.0);

        final Widget card = Container(
          key: const ValueKey<String>('medal-reveal'),
          constraints: const BoxConstraints(maxWidth: 330),
          padding: const EdgeInsets.fromLTRB(12, 10, 18, 10),
          decoration: BoxDecoration(
            color: p.isDark
                ? Colors.black.withValues(alpha: 0.82)
                : Colors.white.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: tint.withValues(alpha: 0.4)),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: tint.withValues(alpha: p.isDark ? 0.32 : 0.22),
                blurRadius: 26,
                offset: const Offset(0, 10),
              ),
              ...softShadow,
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(
                width: 82,
                height: 82,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    if (!reduceMotion)
                      Positioned.fill(
                        child: CustomPaint(
                          key: const ValueKey<String>('medal-burst'),
                          painter: _BurstPainter(progress: burst, color: tint),
                        ),
                      ),
                    Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0016)
                        ..rotateY(
                          reduceMotion
                              ? 0
                              : (1 - Curves.easeOutCubic.transform(
                                  (t / 0.5).clamp(0.0, 1.0),
                                )) *
                                  -1.5,
                        ),
                      child: Transform.scale(
                        scale: reduceMotion
                            ? 1
                            : 0.55 +
                                0.45 *
                                    Curves.elasticOut.transform(
                                      (t / 0.6).clamp(0.0, 1.0),
                                    ),
                        child: TierMedal(
                          key: const ValueKey<String>('medal-reveal-medal'),
                          tierId: value.tier.id,
                          size: 68,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 11,
                          color: tint,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'NEW RANK',
                          style: T.label(6.8, tint, spacing: 1.6),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value.label.toUpperCase(),
                        style: T.display(19, p.foreground),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subject.toUpperCase(),
                      style: T.label(7, p.slateMuted, spacing: 1.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

        return Opacity(
          opacity: math.min(enter, leave),
          child: Transform.translate(
            offset: Offset(0, -12 * (1 - Curves.easeOutCubic.transform(enter))),
            child: Transform.scale(
              scale: 0.92 + 0.08 * Curves.easeOutCubic.transform(enter),
              child: card,
            ),
          ),
        );
      },
    );
  }
}

/// Rings and rays that spread from the medal while it lands.
class _BurstPainter extends CustomPainter {
  const _BurstPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.shortestSide / 2;
    final double fade = 1 - progress;

    final Paint ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..isAntiAlias = true
      ..color = color.withValues(alpha: 0.42 * fade);
    canvas.drawCircle(center, radius * (0.42 + 0.42 * progress), ring);
    canvas.drawCircle(
      center,
      radius * (0.3 + 0.52 * progress),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..isAntiAlias = true
        ..color = color.withValues(alpha: 0.24 * fade),
    );

    final Paint ray = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = true
      ..color = color.withValues(alpha: 0.34 * fade);
    for (int i = 0; i < 12; i++) {
      final double angle = i * math.pi / 6 + progress * 0.55;
      final double inner = radius * (0.52 + 0.18 * progress);
      final double outer = radius * (0.66 + 0.3 * progress);
      final Offset a = center + Offset(math.cos(angle), math.sin(angle)) * inner;
      final Offset b = center + Offset(math.cos(angle), math.sin(angle)) * outer;
      final Offset side = Offset(-math.sin(angle), math.cos(angle)) * 1.5;
      canvas.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx + side.dx, b.dy + side.dy)
          ..lineTo(b.dx - side.dx, b.dy - side.dy)
          ..close(),
        ray,
      );
    }

    final Paint spark = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = true
      ..color = color.withValues(alpha: 0.5 * fade);
    for (int i = 0; i < 6; i++) {
      final double angle = i * math.pi / 3 + 0.4;
      final double distance = radius * (0.3 + 0.62 * progress);
      canvas.drawCircle(
        center + Offset(math.cos(angle), math.sin(angle)) * distance,
        1.9 * (1 - 0.5 * progress),
        spark,
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
