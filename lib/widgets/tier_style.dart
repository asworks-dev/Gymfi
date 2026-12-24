// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../strength/ranking.dart';
import '../strength/standards.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/muscles.dart';
import 'tier_medal.dart';

/// Fixed tier palette: grey, bronze, steel, gold, emerald, sapphire, violet and
/// coral. Every colour is a soft mid-light tone with low saturation, so eight
/// colours can sit on one body without fighting each other, and the dark
/// hairline between two regions still reads.
///
/// Untrained is a light neutral grey and Intermediate a deeper steel, so the
/// two never read as the same colour on the body.
Color tierColor(String tierId) => switch (tierId) {
      'untrained' => const Color(0xFFA8B3C1),
      'novice' => const Color(0xFFC9926A),
      'intermediate' => const Color(0xFF7F97B8),
      'proficient' => const Color(0xFFDCB46B),
      'advanced' => const Color(0xFF77BFA1),
      'elite' => const Color(0xFF859FE0),
      'world_class' => const Color(0xFFA98FD8),
      'olympian' => const Color(0xFFE08A8C),
      _ => const Color(0xFFA8B3C1),
    };

/// A darker shade of a tier colour, used as a hairline around a body region.
Color tierRim(String tierId) =>
    Color.lerp(tierColor(tierId), const Color(0xFF26303F), 0.26)!;

/// Glow only from Elite upward.
bool tierGlows(String tierId) =>
    tierId == 'elite' || tierId == 'world_class' || tierId == 'olympian';

/// Fill colour for every painted region of the body map.
///
/// The back is one rank, so its colour also covers the lower back and the
/// traps; the abs rank covers the obliques. Without this expansion those
/// regions stay the neutral body tone and read as untrained.
Map<String, Color> rankMapColors(StrengthReport report) {
  final Map<String, Color> out = <String, Color>{};
  for (final MuscleStrength muscle in report.muscles) {
    final Color color = report.hasValidProfile
        ? tierColor(muscle.placement.tier.id)
        : tierColor('untrained');
    for (final String region in rankGroupIds(muscle.muscleId)) {
      out[region] = color;
    }
  }
  return out;
}

/// The regions that earn an Elite-or-above glow, expanded the same way.
Set<String> rankMapGlows(StrengthReport report) {
  final Set<String> out = <String>{};
  if (!report.hasValidProfile) return out;
  for (final MuscleStrength muscle in report.muscles) {
    if (!muscle.hasData || !tierGlows(muscle.placement.tier.id)) continue;
    out.addAll(rankGroupIds(muscle.muscleId));
  }
  return out;
}

/// Red-gold gets a two-stop fill; every other tier is a solid disc.
List<Color> tierGradient(String tierId) => tierId == 'olympian'
    ? const <Color>[Color(0xFFE08A8C), Color(0xFFDDAF74)]
    : <Color>[tierColor(tierId), tierColor(tierId)];

/// Ink for text on a tier colour. Every tier is mid-light, so a dark ink reads
/// on all eight.
const Color _tierInk = Color(0xFF1B2432);

/// A filled disc with the index inside. Decorative; the label is separate so
/// screen readers can read the placement once.
class TierMedallion extends StatelessWidget {
  const TierMedallion({
    super.key,
    required this.placement,
    this.size = 104,
    this.idle = false,
  });

  final TierPlacement placement;
  final double size;

  /// True for the no-profile state: grey with a lock.
  final bool idle;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final String tierId = idle ? 'untrained' : placement.tier.id;
    final Color tint = idle ? p.slateMuted : tierColor(tierId);
    final bool glow = !idle && tierGlows(tierId);
    return Semantics(
      label: idle
          ? 'Rank locked until your profile is complete'
          : '${placement.label}, index ${placement.index.round()}',
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: idle
                ? <Color>[p.subCard, p.subCard]
                : tierGradient(tierId),
          ),
          border: Border.all(
            color: p.isDark
                ? Colors.white.withValues(alpha: 0.22)
                : Colors.white.withValues(alpha: 0.75),
            width: 2,
          ),
          boxShadow: glow
              ? <BoxShadow>[
                  BoxShadow(
                    color: tint.withValues(alpha: 0.35),
                    blurRadius: 24,
                    spreadRadius: 2,
                  ),
                ]
              : softShadow,
        ),
        child: idle
            ? Icon(Icons.lock_outline_rounded, size: size * 0.34, color: p.slateMuted)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${placement.index.round()}',
                      style: T.number(size * 0.34, _tierInk)
                          .copyWith(height: 1),
                    ),
                  ),
                  const SizedBox(height: 1),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'INDEX',
                      style: T.label(size * 0.07, _tierInk, spacing: 1.1),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Thin progress bar toward the next tier.
class TierProgressBar extends StatelessWidget {
  const TierProgressBar({
    super.key,
    required this.progress,
    required this.color,
    this.height = 7,
  });

  final double progress;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final double value = progress.isFinite ? progress.clamp(0.0, 1.0) : 0;
    return Semantics(
      label: 'Progress to the next tier: ${(value * 100).round()} percent',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Container(
          height: height,
          color: p.border,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: value,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(height),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small coloured dot + tier name, used by the legend and rows.
class TierDot extends StatelessWidget {
  const TierDot({super.key, required this.color, this.size = 9});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: tierGlowsForColor(color)
              ? <BoxShadow>[
                  BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 8),
                ]
              : null,
        ),
      );
}

/// Kept for the legend: glow is a property of the colour's tier only.
bool tierGlowsForColor(Color color) =>
    color == tierColor('elite') ||
    color == tierColor('world_class') ||
    color == tierColor('olympian');

/// Format a tier colour for text on a light card.
Color tierReadable(Color color) => color;

/// The eight tiers as one strip of medals.
///
/// Reached tiers keep their colour, the tier you are on now stands taller with
/// a halo, and tiers ahead stay grey. The index bands live in the guide.
class TierLadder extends StatelessWidget {
  const TierLadder({
    super.key,
    required this.tierIndex,
    this.showLabels = true,
    this.medalSize = 26,
  });

  /// Index into [kStrengthTiers]. Use -1 for no rank yet.
  final int tierIndex;
  final bool showLabels;
  final double medalSize;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final bool any = tierIndex >= 0 && tierIndex < kStrengthTiers.length;
    return Semantics(
      label: any
          ? 'Tier ladder. You are at ${kStrengthTiers[tierIndex].label}.'
          : 'Tier ladder. No rank yet.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: medalSize * 1.5,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                for (int i = 0; i < kStrengthTiers.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 2),
                  Expanded(
                    child: Center(
                      child: AnimatedScale(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                        scale: any && i == tierIndex ? 1.12 : 0.92,
                        child: TierMedal(
                          key: ValueKey<String>(
                            'tier-medal-${kStrengthTiers[i].id}',
                          ),
                          tierId: kStrengthTiers[i].id,
                          size: medalSize,
                          dim: !any || i > tierIndex,
                          glow: any && i == tierIndex,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (showLabels) ...<Widget>[
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                Text(
                  kStrengthTiers.first.label.toUpperCase(),
                  style: T.label(6.2, p.slateMuted, spacing: 0.8),
                ),
                const Spacer(),
                Text(
                  kStrengthTiers.last.label.toUpperCase(),
                  style: T.label(6.2, p.slateMuted, spacing: 0.8),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
