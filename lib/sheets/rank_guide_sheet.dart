// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../strength/standards.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/tier_medal.dart';
import '../widgets/tier_style.dart';

/// Opens the guide to every tier, with the user's own tier marked.
Future<void> showRankGuideSheet(BuildContext context, {int currentIndex = -1}) =>
    showAppSheet<void>(
      context: context,
      builder: (BuildContext _) => RankGuideSheet(currentTierIndex: currentIndex),
    );

/// The eight tiers on one index, with the band and the meaning of each.
///
/// This is the answer to "what does this rank actually mean": the time in the
/// gym, the level of strength and the share of lifters each band describes.
class RankGuideSheet extends StatelessWidget {
  const RankGuideSheet({super.key, this.currentTierIndex = -1});

  final int currentTierIndex;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return SheetFrame(
      title: 'What ranks mean',
      subtitle: 'Eight tiers on one index',
      onClose: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
            decoration: BoxDecoration(
              color: p.primary.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.primary.withValues(alpha: 0.22)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.straighten_rounded, size: 13, color: p.primary),
                    const SizedBox(width: 6),
                    Text(
                      'THE INDEX',
                      style: T.label(7.5, p.primary, spacing: 1.3),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  'Your index compares your best lift to a strong lifter of '
                  'your sex, age, height and weight. 100 is Proficient, the '
                  'reference point. Every tier is a band of that index.',
                  style: T.body(12, p.slateSecondary, height: 1.55),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (int i = 0; i < kStrengthTiers.length; i++) ...<Widget>[
            _TierRow(
              tier: kStrengthTiers[i],
              next: i + 1 < kStrengthTiers.length ? kStrengthTiers[i + 1] : null,
              current: i == currentTierIndex,
            ),
            if (i < kStrengthTiers.length - 1) const SizedBox(height: 8),
          ],
          const SizedBox(height: 14),
          Text(
            'ONE REFERENCE LIFT RANKS EACH MUSCLE. A PR ON ANOTHER EXERCISE IS '
            'KEPT IN THAT MUSCLE\'S HISTORY.',
            textAlign: TextAlign.center,
            style: T.label(6.8, p.slateMuted, spacing: 1.1)
                .copyWith(height: 1.6),
          ),
        ],
      ),
    );
  }
}

class _TierRow extends StatelessWidget {
  const _TierRow({
    required this.tier,
    required this.next,
    required this.current,
  });

  final StrengthTier tier;
  final StrengthTier? next;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Color tint = tierColor(tier.id);
    final String band = next == null
        ? 'INDEX ${tier.startIndex.round()}+'
        : 'INDEX ${tier.startIndex.round()}–${next!.startIndex.round()}';
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      decoration: BoxDecoration(
        color: current
            ? tint.withValues(alpha: p.isDark ? 0.18 : 0.10)
            : (p.isDark ? p.subCard : Colors.white.withValues(alpha: 0.6)),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: current ? tint.withValues(alpha: 0.55) : p.hairline,
          width: current ? 1.6 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // The medal the tier is worth, in place of its index number.
          TierMedal(
            key: ValueKey<String>('guide-medal-${tier.id}'),
            tierId: tier.id,
            size: 38,
            glow: current,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        tier.label.toUpperCase(),
                        style: T.title(12.5, p.foreground, spacing: 0.4),
                      ),
                    ),
                    if (current)
                      PillTag(
                        text: 'You',
                        color: tint,
                        fontSize: 6.4,
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  band,
                  style: T.label(6.8, p.slateMuted, spacing: 1),
                ),
                const SizedBox(height: 6),
                Text(
                  tier.meaning,
                  style: T.body(11.5, p.slateSecondary, height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
