// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/progress_photo.dart';
import '../models/user_settings.dart';
import '../models/weight_entry.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/progress_labels.dart';
import '../util/units.dart';
import 'progress_photo_image.dart';
import 'share_profile_row.dart';
import 'stats_ui.dart';
import 'weight_trend.dart';

/// The image the Stats share sheet writes as a PNG: the weight trend and, when
/// chosen, the progress photos under it. Laid out at a fixed width so the saved
/// file looks the same on every screen.
class ProgressShareCard extends StatelessWidget {
  const ProgressShareCard({
    super.key,
    required this.weights,
    required this.unit,
    required this.goal,
    required this.settings,
    this.photos = const <ProgressPhoto>[],
    this.onPickPhoto,
    this.rangeTitle = '',
    this.rangeIsPhase = false,
    this.phaseBreaks = const <int>[],
  });

  static const double width = 360;

  /// Oldest first, the order the line is drawn in.
  final List<WeightEntry> weights;
  final String unit;
  final String goal;

  /// The photo, handle and badge printed at the foot of the card.
  final UserSettings settings;

  /// Shown under the trend, oldest to newest.
  final List<ProgressPhoto> photos;

  /// Set only in the live preview: a tap on a photo (or its badge) asks for a
  /// different one. Left null while the PNG renders, so the badge is never
  /// part of the saved file.
  final ValueChanged<int>? onPickPhoto;

  /// `CUT · OCT 1 – NOV 2, 2026` when one phase is shared, `ALL TIME · …` when
  /// every phase is. Empty prints no range line.
  final String rangeTitle;

  /// True for a single phase, which relabels First and Now as Start and End.
  final bool rangeIsPhase;

  /// Point indexes where a goal phase begins, drawn as dashed breaks.
  final List<int> phaseBreaks;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final String rangeMark = rangeTitle.isEmpty
        ? goalShortLabel(goal).toUpperCase()
        : rangeTitle;
    return Container(
      width: width,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[p.cardStrong, p.background],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: p.border),
      ),
      child: Stack(
        children: <Widget>[
          // The brand sit behind the content, so the card still carries the
          // GymFi name when it is saved alone and shared somewhere else.
          Positioned(
            right: 6,
            top: 112,
            child: IgnorePointer(
              child: Text(
                'GYMFI',
                style: T.display(
                  64,
                  p.primary.withValues(alpha: 0.055),
                  spacing: -2.4,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text('GYM', style: T.display(15, p.foreground, spacing: -0.8)),
                    Text('FI', style: T.display(15, p.primary, spacing: -0.8)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: p.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'PROGRESS',
                        style: T.label(6.2, p.primary, spacing: 1.2),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      weekdayMonthDay(DateTime.now()).toUpperCase(),
                      style: T.label(7, p.slateMuted, spacing: 0.8),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    const Expanded(child: StatsLabel('Weight trend')),
                    if (rangeMark.isNotEmpty)
                      Flexible(
                        child: Text(
                          rangeMark,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: T.label(
                            6.5,
                            p.primary,
                            spacing: 0.6,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  progressChangeLabel(weights, unit),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  // A taller line box keeps the descender of `kg` clear of the
                  // caption below it on short changes like "−3 kg".
                  style: T.display(36, p.primary, spacing: -1.4)
                      .copyWith(height: 1.24),
                ),
                const SizedBox(height: 3),
                Text(
                  progressSinceLabel(weights),
                  style: T.label(8, p.slateSecondary, spacing: 1.1),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 96,
                  child: Stack(
                    children: <Widget>[
                      Positioned(
                        right: 2,
                        bottom: 8,
                        child: IgnorePointer(
                          child: Text(
                            'GYMFI',
                            style: T.display(
                              26,
                              p.primary.withValues(alpha: 0.08),
                              spacing: -1,
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: weights.isEmpty
                            ? Center(
                                child: Text(
                                  'NO WEIGH-INS YET',
                                  style: T.label(8, p.slateMuted, spacing: 1.2),
                                ),
                              )
                            : CustomPaint(
                                painter: TrendLinePainter(
                                  xs: _xs(weights.length),
                                  ys: _ys(),
                                  color: p.primary,
                                  fill: p.primary.withValues(alpha: 0.12),
                                  breaks: phaseBreaks,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    _ShareStat(
                      label: rangeIsPhase ? 'Start' : 'First',
                      value: weights.isEmpty
                          ? '—'
                          : '${trimNumber(fromKg(toKg(weights.first.weight, weights.first.unit), unit))} $unit',
                    ),
                    _ShareStat(
                      label: rangeIsPhase ? 'End' : 'Now',
                      value: weights.isEmpty
                          ? '—'
                          : '${trimNumber(fromKg(toKg(weights.last.weight, weights.last.unit), unit))} $unit',
                    ),
                    _ShareStat(label: 'Weigh-ins', value: '${weights.length}'),
                  ],
                ),
                if (photos.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (int i = 0; i < photos.length; i++) ...<Widget>[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            children: <Widget>[
                              SizedBox(
                                height: 132,
                                child: Stack(
                                  children: <Widget>[
                                    Positioned.fill(
                                      child: GestureDetector(
                                        key: ValueKey<String>('share-photo-slot-$i'),
                                        behavior: HitTestBehavior.opaque,
                                        onTap: onPickPhoto == null
                                            ? null
                                            : () => onPickPhoto!(i),
                                        child: ProgressPhotoImage(
                                          photo: photos[i],
                                          radius: 10,
                                        ),
                                      ),
                                    ),
                                    if (onPickPhoto != null)
                                      Positioned(
                                        top: 6,
                                        right: 6,
                                        child: _PickBadge(
                                          slot: i,
                                          onTap: () => onPickPhoto!(i),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                photoDateLabel(parseDateKey(photos[i].date))
                                    .toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.label(7, p.slateMuted, spacing: 0.7),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Container(height: 1, color: p.hairline),
                const SizedBox(height: 10),
                ShareProfileRow(
                  settings: settings,
                  avatarSize: 24,
                  handleSize: 8.5,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'MADE WITH ',
                        style: T.label(6.5, p.slateMuted, spacing: 0.9),
                      ),
                      Text(
                        'GYMFI',
                        style: T.label(
                          6.5,
                          p.primary,
                          spacing: 0.9,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const double _pad = 6;

  List<double> _xs(int count) {
    final double usable = width - 40 - _pad * 2;
    if (count <= 1) return <double>[width / 2 - 20];
    final double step = usable / (count - 1);
    return <double>[for (int i = 0; i < count; i++) _pad + i * step];
  }

  List<double> _ys() {
    const double height = 96;
    if (weights.isEmpty) return const <double>[];
    final List<double> values = <double>[
      for (final WeightEntry entry in weights) fromKg(entry.weight, unit),
    ];
    final double low = values.reduce(math.min);
    final double high = values.reduce(math.max);
    final double span = math.max(0.8, high - low);
    final double minY = low - span * 0.18;
    final double maxY = high + span * 0.18;
    return <double>[
      for (final double value in values)
        (height - 8) - ((value - minY) / (maxY - minY)) * (height - 16),
    ];
  }
}

/// The small gallery mark the preview shows on a photo. It is never part of
/// the saved PNG: the sheet passes no callback while it renders one.
class _PickBadge extends StatelessWidget {
  const _PickBadge({required this.slot, required this.onTap});

  final int slot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Semantics(
      button: true,
      label: slot == 0 ? 'Change the first photo' : 'Change the latest photo',
      child: GestureDetector(
        key: ValueKey<String>('share-photo-pick-$slot'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: p.primary,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.5),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.24),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(
            Icons.photo_library_outlined,
            size: 13,
            color: p.onPrimary,
          ),
        ),
      ),
    );
  }
}

class _ShareStat extends StatelessWidget {
  const _ShareStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: T.number(15, p.foreground)),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              label.toUpperCase(),
              style: T.label(6.8, p.slateMuted, spacing: 0.9),
            ),
          ),
        ],
      ),
    );
  }
}
