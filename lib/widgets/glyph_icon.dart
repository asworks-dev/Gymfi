// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../util/day_icon.dart';

/// Draws one of the supplied PNG glyphs in a single flat colour. The PNGs are
/// black silhouettes with transparent padding, so `srcIn` turns them into a tint
/// that matches the Material icons next to them.
class AssetGlyph extends StatelessWidget {
  const AssetGlyph({
    super.key,
    required this.asset,
    required this.size,
    required this.color,
  });

  final String asset;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ColorFiltered(
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      child: Image.asset(
        asset,
        width: size,
        height: size,
        filterQuality: FilterQuality.high,
        gaplessPlayback: true,
      ),
    );
  }
}

/// Draws a day glyph: a Material icon, or the supplied PNG art, in one size and
/// one colour.
class GlyphIcon extends StatelessWidget {
  const GlyphIcon({
    super.key,
    required this.glyph,
    required this.size,
    required this.color,
  });

  final DayGlyph glyph;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final String? asset = glyph.asset;
    if (asset == null) {
      return Icon(glyph.icon, size: size, color: color);
    }
    return AssetGlyph(asset: asset, size: size, color: color);
  }
}
