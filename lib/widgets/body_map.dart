// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.
// Contains parts adapted from GymMane 2.7.0 (Copyright (C) 2026 InlitX,
// GPL-3.0-only with its section 7(b) attribution term). See CREDITS.md.

import 'package:material_ui/material_ui.dart';

import '../data/body_art.dart';
import '../data/body_svg.dart';
import '../theme/app_colors.dart';
import '../util/heat_tone.dart';
import '../util/svg_path.dart';

/// Front/back body silhouette with the trained muscles tinted.
/// Ported from GymMane 2.7.0 (`lib/widgets/body_map.dart`), minus the tap hit
/// testing: the muscle list underneath is the accessible way to inspect one.
const double kBodyAspect = bodyViewH / bodyViewW;

class BodyHeatMap extends StatelessWidget {
  const BodyHeatMap({
    super.key,
    required this.sex,
    required this.tone,
    required this.intensity,
    this.focus,
  });

  final String sex;
  final String tone;

  /// Muscle id → 0..1.
  final Map<String, double> intensity;
  final String? focus;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final BodyArt art = bodyArtFor(sex);
    final List<Color> ramp = heatRamp(p, tone);
    final Map<String, Color> colors = <String, Color>{
      for (final String id in art.fills.keys)
        id: (intensity[id] ?? 0) <= 0
            ? _idle(p)
            : ramp[((intensity[id]! * ramp.length).ceil() - 1).clamp(0, ramp.length - 1)],
    };
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        return CustomPaint(
          size: Size(width, width * kBodyAspect),
          painter: _BodyPainter(
            art: art,
            palette: p,
            colors: colors,
            focus: focus,
            token: <String>[
              for (final String id in art.fills.keys) '$id${intensity[id] ?? 0}',
              focus ?? '',
              tone,
              p.isDark ? 'd' : 'l',
            ].join(','),
          ),
        );
      },
    );
  }
}

Color _idle(AppColors p) => Color.lerp(p.subCard, p.slateMuted, 0.32)!;

class _BodyPainter extends CustomPainter {
  const _BodyPainter({
    required this.art,
    required this.palette,
    required this.colors,
    required this.focus,
    required this.token,
  });

  final BodyArt art;
  final AppColors palette;
  final Map<String, Color> colors;
  final String? focus;
  final String token;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / bodyViewW);

    final Color main = palette.subCard;
    final Color lite = Color.lerp(palette.subCard, palette.slateMuted, 0.14)!;

    void fill(String data, Color color) => canvas.drawPath(
          svgPath(data),
          Paint()
            ..color = color
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );

    final bool cut = art.head.isNotEmpty;
    if (cut) {
      // The female silhouette draws the head separately so the hair can sit
      // outside the neckline clip.
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(-bodyViewW, art.headCut, bodyViewW * 2, bodyViewH * 2));
    }
    for (final String data in art.base) {
      fill(data, main);
    }
    for (final String data in art.lite) {
      fill(data, lite);
    }
    if (cut) {
      canvas.restore();
      for (final String data in art.head) {
        fill(data, lite);
      }
    }

    canvas.save();
    if (art.headInner.isNotEmpty) {
      final Path clip = Path()
        ..addRect(Rect.fromLTRB(-bodyViewW, art.headCut, bodyViewW * 2, bodyViewH * 2));
      for (final String data in art.headInner) {
        clip.addPath(svgPath(data), Offset.zero);
      }
      canvas.clipPath(clip);
    }
    for (final MapEntry<String, List<String>> entry in art.fills.entries) {
      final Color color = colors[entry.key] ?? _idle(palette);
      for (final String data in entry.value) {
        fill(data, color);
      }
    }

    final String? outlined = focus;
    if (outlined != null) {
      final Paint stroke = Paint()
        ..color = palette.foreground
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..isAntiAlias = true;
      for (final String data in art.fills[outlined] ?? const <String>[]) {
        canvas.drawPath(svgPath(data), stroke);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BodyPainter oldDelegate) => oldDelegate.token != token;
}
