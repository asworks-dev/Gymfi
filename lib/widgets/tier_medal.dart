// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// The medal art for each tier, drawn from the PNGs in `assets/medals/`.
const Map<String, String> kTierMedalAssets = <String, String>{
  'untrained': 'assets/medals/untrained.png',
  'novice': 'assets/medals/novice.png',
  'intermediate': 'assets/medals/intermediate.png',
  'proficient': 'assets/medals/proficient.png',
  'advanced': 'assets/medals/advanced.png',
  'elite': 'assets/medals/elite.png',
  'world_class': 'assets/medals/world-class.png',
  'olympian': 'assets/medals/olympian.png',
};

String tierMedalAsset(String tierId) =>
    kTierMedalAssets[tierId] ?? kTierMedalAssets['untrained']!;

/// The medal a tier is worth.
///
/// A tier you have not reached yet is greyed out ([dim]) so the ladder still
/// reads as a path. The art keeps its own transparent background, so it sits on
/// a light and a dark card without a plate.
class TierMedal extends StatelessWidget {
  const TierMedal({
    super.key,
    required this.tierId,
    this.size = 44,
    this.dim = false,
    this.glow = false,
  });

  final String tierId;

  /// Height and width in logical pixels.
  final double size;

  /// True for a tier that has not been reached: grey and faded.
  final bool dim;

  /// A soft halo, used for the tier the user is on now.
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final double ratio = MediaQuery.devicePixelRatioOf(context);
    Widget medal = Image.asset(
      tierMedalAsset(tierId),
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      cacheWidth: (size * ratio).round(),
      excludeFromSemantics: true,
    );
    if (dim) {
      // Muted, not grey: the medal you have not reached yet stays recognisable
      // so the ladder reads as a set to collect.
      medal = Opacity(
        opacity: 0.5,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            0.646, 0.322, 0.032, 0, 0,
            0.646, 0.322, 0.032, 0, 0,
            0.646, 0.322, 0.032, 0, 0,
            0, 0, 0, 1, 0,
          ]),
          child: medal,
        ),
      );
    }
    if (!glow) return SizedBox(width: size, height: size, child: medal);
    final AppColors p = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF000000).withValues(alpha: p.isDark ? 0.5 : 0.16),
            blurRadius: size * 0.5,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: medal,
    );
  }
}
