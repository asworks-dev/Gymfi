// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.
// Contains parts adapted from GymMane 2.7.0 (Copyright (C) 2026 InlitX,
// GPL-3.0-only with its section 7(b) attribution term). See CREDITS.md.

import 'package:material_ui/material_ui.dart';

import '../data/body_art.dart';
import '../data/body_svg.dart';
import '../data/body_svg_female.dart';
import '../theme/app_colors.dart';
import '../util/muscles.dart';
import '../util/svg_path.dart';
import 'body_map.dart';

/// Which half of the front-and-back sheet to draw.
///
/// [both] keeps the share card's two figures. [front] and [back] draw one
/// figure at twice the width, which is how the Ranks page fills the screen.
enum BodyView { both, front, back }

/// The front figure ends near x 250 and the back figure starts near x 325, so
/// the centre of the 535-wide view is a safe split.
const double kBodyViewSplit = bodyViewW / 2;

/// Height ÷ width for [view]. A single figure is roughly twice as tall per unit
/// of width because it only uses half of the sheet.
double bodyAspectFor(BodyView view) =>
    view == BodyView.both ? kBodyAspect : bodyViewH / kBodyViewSplit;

/// The neutral tone of the silhouette. It stays clearly lighter than the
/// lightest tier colour, so a filled muscle never merges into the body.
Color bodyBaseColor(AppColors p) =>
    Color.lerp(p.subCard, p.slateMuted, p.isDark ? 0.50 : 0.30)!;

/// The tone of the raised parts: head, hands, feet and the near-side limbs.
Color bodyLiteColor(AppColors p) =>
    Color.lerp(p.subCard, p.slateMuted, p.isDark ? 0.36 : 0.20)!;

/// One merged path around the whole figure. A silhouette without a contour
/// reads as a pale stain at small sizes, so every body view strokes this.
Path bodyOutline(BodyArt art) =>
    _outlines.putIfAbsent(art.id, () {
      Path outline = Path();
      for (final String data in <String>[...art.base, ...art.head]) {
        outline = Path.combine(PathOperation.union, outline, svgPath(data));
      }
      return outline;
    });

final Map<String, Path> _outlines = <String, Path>{};

/// Front-and-back body diagram whose muscle regions carry a strength colour.
///
/// Unlike [BodyHeatMap] this view is interactive: tapping a muscle reports its
/// id. Colours come from the caller (tier styling stays in the UI layer). The
/// muscle grid below the diagram is the keyboard path to the same panels.
class RankBodyMap extends StatelessWidget {
  const RankBodyMap({
    super.key,
    required this.sex,
    required this.colors,
    this.glows = const <String>{},
    this.focus,
    this.onMuscleTap,
    this.view = BodyView.both,
  });

  final String sex;

  /// Muscle id → fill colour. Missing ids keep the neutral body tone.
  final Map<String, Color> colors;

  /// Muscle ids that get an Elite-or-above glow.
  final Set<String> glows;

  /// Outlined muscle, used while its panel is open.
  final String? focus;

  final ValueChanged<String>? onMuscleTap;

  /// One figure or both. Defaults to both, which the share card uses.
  final BodyView view;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final BodyArt art = bodyArtFor(sex);
    final Map<String, List<String>> hits =
        sex == 'female' ? femaleHits : muscleHits;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final Size size = Size(width, width * bodyAspectFor(view));
        final Widget canvas = CustomPaint(
          size: size,
          painter: _RankBodyPainter(
            art: art,
            palette: p,
            colors: colors,
            glows: glows,
            focus: focus,
            view: view,
            token: <String>[
              for (final String id in art.fills.keys)
                '$id${colors[id]?.toARGB32() ?? 0}',
              focus ?? '',
              view.name,
              p.isDark ? 'd' : 'l',
            ].join(','),
          ),
        );
        if (onMuscleTap == null) {
          return SizedBox(width: size.width, height: size.height, child: canvas);
        }
        return Semantics(
          label: 'Body diagram. Tap a muscle for its rank, or use the muscle '
              'grid below.',
          button: false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (TapUpDetails details) {
              final double viewW =
                  view == BodyView.both ? bodyViewW : kBodyViewSplit;
              final double offsetX = view == BodyView.back ? kBodyViewSplit : 0;
              final double scale = width <= 0 ? 1 : viewW / width;
              final Offset point =
                  details.localPosition * scale + Offset(offsetX, 0);
              for (final MapEntry<String, List<String>> entry in hits.entries) {
                for (final String data in entry.value) {
                  if (svgPath(data).contains(point)) {
                    // The lower back and the traps belong to the Back rank,
                    // the obliques to the Abs rank.
                    onMuscleTap!(rankedRegionOwner(entry.key));
                    return;
                  }
                }
              }
            },
            child: SizedBox(width: size.width, height: size.height, child: canvas),
          ),
        );
      },
    );
  }
}

Color _idle(AppColors p) =>
    Color.lerp(p.subCard, p.slateMuted, p.isDark ? 0.30 : 0.16)!;

class _RankBodyPainter extends CustomPainter {
  const _RankBodyPainter({
    required this.art,
    required this.palette,
    required this.colors,
    required this.glows,
    required this.focus,
    required this.view,
    required this.token,
  });

  final BodyArt art;
  final AppColors palette;
  final Map<String, Color> colors;
  final Set<String> glows;
  final String? focus;
  final BodyView view;
  final String token;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final double viewW = view == BodyView.both ? bodyViewW : kBodyViewSplit;
    final double scale = size.width / viewW;
    canvas.scale(scale);
    // A single view is the left or right half of the shared sheet.
    if (view == BodyView.back) canvas.translate(-kBodyViewSplit, 0);

    // Hairlines are a fixed 1.1 device pixels whatever the figure is drawn at,
    // so they never vanish on a small tile or turn into bars on the big map.
    final double hairline = 1.1 / scale;

    void fill(String data, Color color) => canvas.drawPath(
          svgPath(data),
          Paint()
            ..color = color
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );

    final bool cut = art.head.isNotEmpty;
    if (cut) {
      canvas.save();
      canvas.clipRect(
        Rect.fromLTRB(-bodyViewW, art.headCut, bodyViewW * 2, bodyViewH * 2),
      );
    }
    for (final String data in art.base) {
      fill(data, bodyBaseColor(palette));
    }
    for (final String data in art.lite) {
      fill(data, bodyLiteColor(palette));
    }
    if (cut) {
      canvas.restore();
      for (final String data in art.head) {
        fill(data, bodyLiteColor(palette));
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

    // Elite-or-above glow behind the muscle fill. Kept faint: several glowing
    // regions at once must still read as one body.
    for (final String id in glows) {
      final Color? color = colors[id];
      if (color == null) continue;
      final Paint glow = Paint()
        ..color = color.withValues(alpha: 0.28)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6)
        ..isAntiAlias = true;
      for (final String data in art.fills[id] ?? const <String>[]) {
        canvas.drawPath(svgPath(data), glow);
      }
    }

    // Neutral regions first, then the ranked ones. The art overlaps in places
    // (the traps sit over the deltoids), so this keeps every ranked colour on
    // top of a region that has no rank.
    for (final bool ranked in <bool>[false, true]) {
      for (final MapEntry<String, List<String>> entry in art.fills.entries) {
        if (colors.containsKey(entry.key) != ranked) continue;
        final Color color = colors[entry.key] ?? _idle(palette);
        for (final String data in entry.value) {
          fill(data, color);
        }
      }
    }

    // A neutral hairline around every region separates the muscles. One line
    // colour for all eight tiers means no two colours ever clash along an edge.
    final Paint rim = Paint()
      ..color = palette.foreground.withValues(
        alpha: palette.isDark ? 0.34 : 0.26,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = hairline
      ..isAntiAlias = true;
    for (final List<String> paths in art.fills.values) {
      for (final String data in paths) {
        canvas.drawPath(svgPath(data), rim);
      }
    }

    if (focus != null) {
      final Paint stroke = Paint()
        ..color = palette.foreground
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4 / scale
        ..isAntiAlias = true;
      // The back outline includes the lower back and the traps, the abs
      // outline includes the obliques.
      for (final String region in rankGroupIds(focus!)) {
        for (final String data in art.fills[region] ?? const <String>[]) {
          canvas.drawPath(svgPath(data), stroke);
        }
      }
    }
    canvas.restore();

    // The outer contour of the whole figure.
    canvas.drawPath(
      bodyOutline(art),
      Paint()
        ..color = palette.foreground.withValues(
          alpha: palette.isDark ? 0.46 : 0.40,
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 / scale
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_RankBodyPainter oldDelegate) => oldDelegate.token != token;
}
