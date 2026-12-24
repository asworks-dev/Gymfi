// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/body_art.dart';
import '../data/body_svg.dart';
import '../theme/app_colors.dart';
import '../util/muscles.dart';
import '../util/svg_path.dart';
import 'rank_body_map.dart';

/// Muscles that sit on the back figure. Everything else is drawn on the front.
const Set<String> _backMuscles = <String>{
  'back',
  'lowerback',
  'triceps',
  'hamstrings',
  'glutes',
  'calves',
  'trapezius',
};

/// A small whole-body mark with one rank lit.
///
/// The tile used to show only the muscle's own outline, which read as a blob.
/// This draws the full front or back silhouette in a neutral tone and fills the
/// ranked regions in their tier colour, so the mark says "where on the body".
/// A rank can cover several regions: Back lights the lats, the lower back and
/// the traps, Abs lights the six-pack and the obliques.
class MuscleGlyph extends StatelessWidget {
  const MuscleGlyph({
    super.key,
    required this.muscleId,
    required this.sex,
    required this.color,
    this.size = 52,
  });

  final String muscleId;
  final String sex;
  final Color color;

  /// Height of the silhouette. The width follows the body's own ratio.
  final double size;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final BodyArt art = bodyArtFor(sex);
    final List<String> ids = rankGroupIds(muscleId);
    final bool back = ids.any(_backMuscles.contains);
    final List<String> all = <String>[
      for (final String id in ids) ...?art.fills[id],
    ];
    final List<String> side = <String>[
      for (final String data in all)
        if ((svgPath(data).getBounds().center.dx >= bodyViewW / 2) == back)
          data,
    ];
    final List<String> paths = side.isEmpty ? all : side;
    final double width = size * kBodyViewSplit / bodyViewH;
    return SizedBox(
      width: width,
      height: size,
      child: CustomPaint(
        painter: _BodyMarkPainter(
          art: art,
          back: back,
          // Lighter than the big map: at 48 px wide the lit muscle needs the
          // clearest possible step from the body around it.
          baseColor: Color.lerp(p.subCard, p.slateMuted, p.isDark ? 0.32 : 0.18)!,
          liteColor: Color.lerp(p.subCard, p.slateMuted, p.isDark ? 0.22 : 0.10)!,
          lineColor: p.foreground,
          dark: p.isDark,
          musclePaths: paths,
          color: color,
          token: '${muscleId}_${color.toARGB32()}_$size',
        ),
      ),
    );
  }
}

class _BodyMarkPainter extends CustomPainter {
  const _BodyMarkPainter({
    required this.art,
    required this.back,
    required this.baseColor,
    required this.liteColor,
    required this.lineColor,
    required this.dark,
    required this.musclePaths,
    required this.color,
    required this.token,
  });

  final BodyArt art;
  final bool back;
  final Color baseColor;
  final Color liteColor;
  final Color lineColor;
  final bool dark;
  final List<String> musclePaths;
  final Color color;
  final String token;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.clipRect(Offset.zero & size);
    final double scale = math.min(
      size.width / kBodyViewSplit,
      size.height / bodyViewH,
    );
    canvas.translate((size.width - kBodyViewSplit * scale) / 2, 0);
    canvas.scale(scale);
    if (back) canvas.translate(-kBodyViewSplit, 0);

    void fill(String data, Color fillColor) => canvas.drawPath(
      svgPath(data),
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    canvas.save();
    final bool cut = art.head.isNotEmpty;
    if (cut) {
      canvas.save();
      canvas.clipRect(
        Rect.fromLTRB(-bodyViewW, art.headCut, bodyViewW * 2, bodyViewH * 2),
      );
    }
    for (final String data in art.base) {
      fill(data, baseColor);
    }
    for (final String data in art.lite) {
      fill(data, liteColor);
    }
    if (cut) {
      canvas.restore();
      for (final String data in art.head) {
        fill(data, liteColor);
      }
    }

    canvas.save();
    if (art.headInner.isNotEmpty) {
      final Path clip = Path()
        ..addRect(
          Rect.fromLTRB(-bodyViewW, art.headCut, bodyViewW * 2, bodyViewH * 2),
        );
      for (final String data in art.headInner) {
        clip.addPath(svgPath(data), Offset.zero);
      }
      canvas.clipPath(clip);
    }

    // Every region gets its own hairline first, so the mark reads as a body
    // with muscles rather than a flat silhouette. Regions on the other half of
    // the sheet fall outside the clip, so only this side is outlined.
    final Paint hair = Paint()
      ..color = lineColor.withValues(alpha: dark ? 0.26 : 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9 / scale
      ..isAntiAlias = true;
    for (final List<String> paths in art.fills.values) {
      for (final String data in paths) {
        canvas.drawPath(svgPath(data), hair);
      }
    }

    // The lit muscle, ringed by a firmer neutral line so its shape stays
    // readable at 30 px wide.
    final Paint edge = Paint()
      ..color = lineColor.withValues(alpha: dark ? 0.40 : 0.32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1 / scale
      ..isAntiAlias = true;
    for (final String data in musclePaths) {
      final Path shape = svgPath(data);
      canvas.drawPath(
        shape,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
      canvas.drawPath(shape, edge);
    }
    canvas.restore();
    canvas.restore();

    // The whole figure gets a contour, or the mark melts into the tile.
    canvas.drawPath(
      bodyOutline(art),
      Paint()
        ..color = lineColor.withValues(alpha: dark ? 0.46 : 0.40)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 / scale
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_BodyMarkPainter oldDelegate) =>
      oldDelegate.token != token;
}
