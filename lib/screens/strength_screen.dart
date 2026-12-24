// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/catalog_exercise.dart';
import '../sheets/log_lift_sheet.dart';
import '../sheets/muscle_rank_sheet.dart';
import '../sheets/rank_guide_sheet.dart';
import '../sheets/share_sheet.dart';
import '../state/app_state.dart';
import '../strength/profile_adapter.dart';
import '../strength/ranking.dart';
import '../strength/standards.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/units.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/medal_reveal.dart';
import '../widgets/muscle_glyph.dart';
import '../widgets/rank_body_map.dart';
import '../widgets/share_cards.dart';
import '../widgets/tier_medal.dart';
import '../widgets/tier_style.dart';
import 'settings_screen.dart';

/// Ranks page: one large body diagram coloured by tier, the overall rank and a
/// tile per muscle.
///
/// Each muscle is its own rank. The page only reads [buildStrengthReport]; every
/// formula lives in `lib/strength/`.
class StrengthScreen extends StatefulWidget {
  const StrengthScreen({super.key, this.active});

  /// Whether the Ranks page is the open one. A notifier instead of a bool, so
  /// the shell can keep one page instance alive and the page wakes only when it
  /// becomes visible. A rank-up animation waits for that moment.
  final ValueNotifier<bool>? active;

  @override
  State<StrengthScreen> createState() => _StrengthScreenState();
}

class _StrengthScreenState extends State<StrengthScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rankUp = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  Map<String, _RankMark>? _lastRanks;
  TierPlacement? _rankUpPlacement;
  String _rankUpSubject = '';
  bool _postFrameScheduled = false;

  @override
  void initState() {
    super.initState();
    widget.active?.addListener(_onActiveChanged);
  }

  @override
  void didUpdateWidget(StrengthScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active == widget.active) return;
    oldWidget.active?.removeListener(_onActiveChanged);
    widget.active?.addListener(_onActiveChanged);
  }

  /// Coming back to the page re-reads the ranks, so a rank that moved while
  /// another page was open still shows its banner.
  void _onActiveChanged() {
    if (widget.active?.value ?? false) setState(() {});
  }

  @override
  void dispose() {
    widget.active?.removeListener(_onActiveChanged);
    _rankUp.dispose();
    super.dispose();
  }

  /// Watches the overall rank and every muscle rank. Any rank that moves
  /// up while the tab is visible raises one banner for the highest new rank.
  void _syncRankUp(StrengthReport report) {
    final Map<String, _RankMark> current = <String, _RankMark>{
      'overall': _RankMark(report.overall, 'OVERALL'),
      for (final MuscleStrength muscle in report.muscles)
        muscle.muscleId: _RankMark(
          muscle.placement,
          muscle.label.toUpperCase(),
        ),
    };
    final Map<String, _RankMark>? previous = _lastRanks;
    if (previous == null) {
      _lastRanks = current;
      return;
    }
    if (!(widget.active?.value ?? true)) return;

    _RankMark? best;
    current.forEach((String key, _RankMark now) {
      final _RankMark? was = previous[key];
      if (was == null || now.ordinal <= was.ordinal) return;
      if (best == null || now.ordinal > best!.ordinal) best = now;
    });
    _lastRanks = current;
    if (best == null || _postFrameScheduled) return;

    _rankUpPlacement = best!.placement;
    _rankUpSubject = best!.subject;
    _postFrameScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _postFrameScheduled = false;
      if (!mounted) return;
      _rankUp.forward(from: 0);
    });
  }

  Future<void> _openMuscle(MuscleStrength muscle) async {
    final String? result = await showMuscleRankSheet(context, muscle.muscleId);
    if (!mounted) return;
    if (result == 'add') {
      await showLogLiftSheet(
        context,
        muscleId: muscle.muscleId,
        liftId: muscle.lift.standard.id,
      );
    }
  }

  void _openBodyMuscle(String id) {
    if (!kRankedMuscleIds.contains(id)) {
      showAppSheet<void>(
        context: context,
        builder: (BuildContext _) => _UnrankedMuscleSheet(muscleId: id),
      );
      return;
    }
    final AppState state = AppScope.read(context);
    _openMuscle(_reportFor(state).muscleById(id));
  }

  void _openSettings() => Navigator.of(context).push(settingsPageRoute());

  int? _reportKey;
  StrengthReport? _reportCache;

  /// Rebuild only when training, PRs or the body frame change. A meal log or a
  /// weigh-in no longer re-runs the whole rank pass while all tabs are mounted.
  StrengthReport _reportFor(AppState state) {
    final int key = Object.hash(
      Object.hashAll(state.workoutLogs),
      Object.hashAll(state.manualLifts),
      state.settings.weightKg,
      state.settings.heightCm,
      state.settings.age,
      state.settings.sex,
      state.settings.unit,
    );
    final StrengthReport? cached = _reportCache;
    if (cached != null && _reportKey == key) return cached;
    _reportKey = key;
    final StrengthReport report = buildStrengthReport(
      profile: strengthProfileFrom(state.settings),
      logs: state.workoutLogs,
      manualLifts: state.manualLifts,
    );
    _reportCache = report;
    return report;
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;
    final StrengthProfile profile = strengthProfileFrom(state.settings);
    final StrengthReport report = _reportFor(state);
    _syncRankUp(report);

    final Map<String, Color> colors = rankMapColors(report);
    final Set<String> glows = rankMapGlows(report);
    final String unit = state.settings.unit;

    return Stack(
      children: <Widget>[
        SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 28),
          child: CenteredBody(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _Header(
                  onShare: () =>
                      showShareSheet(context, initial: ShareKind.rank),
                ),
                const SizedBox(height: 14),
                if (!profile.isValid) ...<Widget>[
                  _ProfilePrompt(
                    profile: profile,
                    onOpenSettings: _openSettings,
                  ),
                  const SizedBox(height: 12),
                ],
                _RankStage(
                  report: report,
                  colors: colors,
                  glows: glows,
                  onMuscleTap: _openBodyMuscle,
                  onOpenSettings: _openSettings,
                ),
                const SizedBox(height: 8),
                _RankGuideLink(
                  tierIndex: profile.isValid ? report.overall.tierIndex : -1,
                ),
                const SizedBox(height: 22),
                _SectionTitle(
                  icon: Icons.accessibility_new_rounded,
                  label: 'MUSCLE RANKS',
                  hint: 'TAP ONE FOR THE FULL STORY',
                ),
                const SizedBox(height: 10),
                _MuscleGrid(
                  muscles: report.muscles,
                  sex: report.profile.sex,
                  validProfile: profile.isValid,
                  unit: unit,
                  onTap: _openMuscle,
                  onAddPr: () => showLogLiftSheet(context),
                ),
                const SizedBox(height: 18),
                Text(
                  'EVERY RANK COMES FROM YOUR BEST SET, TRAINING OR MANUAL PR. '
                  'RANKS USE THE SEX, AGE, HEIGHT AND WEIGHT IN SETTINGS.',
                  textAlign: TextAlign.center,
                  style: T
                      .label(7, p.slateMuted, spacing: 1.1)
                      .copyWith(height: 1.55),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 10,
          left: 16,
          right: 16,
          child: IgnorePointer(
            child: Center(
              child: MedalReveal(
                animation: _rankUp,
                placement: _rankUpPlacement,
                subject: _rankUpSubject,
                reduceMotion: MediaQuery.of(context).disableAnimations,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onShare});

  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(Icons.military_tech_rounded, size: 14, color: p.primary),
                  const SizedBox(width: 6),
                  Text('RANKS', style: T.label(8, p.primary, spacing: 1.8)),
                ],
              ),
              const SizedBox(height: 6),
              Text('Your rank', style: T.display(28, p.foreground)),
              const SizedBox(height: 5),
              Text(
                'How your lifts compare to your frame.',
                style: T.body(12, p.slateSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        RoundIconButton(
          key: const ValueKey<String>('strength-share'),
          icon: Icons.ios_share_rounded,
          tooltip: 'Share rank',
          size: 40,
          iconSize: 18,
          radius: 14,
          onTap: onShare,
        ),
      ],
    );
  }
}

/// The body diagram and the overall rank plaque.
///
/// The stage takes about two thirds of the screen so the diagram is the first
/// thing the eye lands on. Front and back show together, side by side, and the
/// plaque floats at the bottom, clear of the feet.
class _RankStage extends StatelessWidget {
  const _RankStage({
    required this.report,
    required this.colors,
    required this.glows,
    required this.onMuscleTap,
    required this.onOpenSettings,
  });

  final StrengthReport report;
  final Map<String, Color> colors;
  final Set<String> glows;
  final ValueChanged<String> onMuscleTap;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final bool valid = report.hasValidProfile;
    final Color tint = valid ? tierColor(report.overall.tier.id) : p.slateMuted;
    final double stageHeight = (MediaQuery.sizeOf(context).height * 0.66).clamp(
      468.0,
      660.0,
    );
    return GymCard(
      radius: 32,
      padding: EdgeInsets.zero,
      child: SizedBox(
        key: const ValueKey<String>('strength-stage'),
        height: stageHeight,
        child: Stack(
          children: <Widget>[
            // A tinted bloom behind the figure keeps the card from reading as
            // an empty white box.
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.2),
                      radius: 1.05,
                      colors: <Color>[
                        tint.withValues(alpha: p.isDark ? 0.22 : 0.14),
                        tint.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: 10,
              right: 10,
              bottom: 96,
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final double ratio = bodyAspectFor(BodyView.both);
                  final double bodyWidth = math.max(
                    200,
                    math.min(
                      constraints.maxWidth - 12,
                      (constraints.maxHeight - 18) / ratio,
                    ),
                  );
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        SizedBox(
                          width: bodyWidth,
                          child: RankBodyMap(
                            sex: report.profile.sex,
                            colors: colors,
                            glows: glows,
                            onMuscleTap: onMuscleTap,
                          ),
                        ),
                        const SizedBox(height: 2),
                        SizedBox(
                          width: bodyWidth,
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  'FRONT',
                                  key: const ValueKey<String>(
                                    'strength-label-front',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: T.label(
                                    6.4,
                                    p.slateMuted,
                                    spacing: 1.3,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  'BACK',
                                  key: const ValueKey<String>(
                                    'strength-label-back',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: T.label(
                                    6.4,
                                    p.slateMuted,
                                    spacing: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Positioned(
              left: 14,
              bottom: 112,
              child: Row(
                children: <Widget>[
                  Icon(Icons.touch_app_rounded, size: 12, color: p.slateMuted),
                  const SizedBox(width: 4),
                  Text(
                    'TAP A MUSCLE',
                    style: T.label(6.4, p.slateMuted, spacing: 1.1),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _RankPlaque(
                report: report,
                onOpenSettings: onOpenSettings,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The tier ladder, tappable, as the way into the guide to what ranks mean.
class _RankGuideLink extends StatelessWidget {
  const _RankGuideLink({required this.tierIndex});

  final int tierIndex;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey<String>('strength-rank-guide'),
        borderRadius: BorderRadius.circular(18),
        onTap: () => showRankGuideSheet(context, currentIndex: tierIndex),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    'TIER LADDER',
                    style: T.label(7.4, p.slateMuted, spacing: 1.4),
                  ),
                  const Spacer(),
                  Text(
                    'WHAT THE RANKS MEAN',
                    style: T.label(7.2, p.primary, spacing: 1),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.chevron_right_rounded, size: 14, color: p.primary),
                ],
              ),
              const SizedBox(height: 8),
              TierLadder(
                tierIndex: tierIndex,
                showLabels: false,
                medalSize: 28,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RankPlaque extends StatelessWidget {
  const _RankPlaque({required this.report, required this.onOpenSettings});

  final StrengthReport report;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final bool valid = report.hasValidProfile;
    final TierPlacement placement = report.overall;
    final Color tint = valid ? tierColor(placement.tier.id) : p.slateMuted;
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      padding: const EdgeInsets.fromLTRB(11, 10, 13, 11),
      decoration: BoxDecoration(
        color: p.isDark
            ? Colors.black.withValues(alpha: 0.55)
            : Colors.white.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.border),
        boxShadow: softShadow,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              TierMedal(
                tierId: valid ? placement.tier.id : 'untrained',
                size: 46,
                dim: !valid,
                glow: valid && tierGlows(placement.tier.id),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'OVERALL RANK',
                      style: T.label(6.2, p.slateMuted, spacing: 1.5),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        valid ? placement.label : 'Rank locked',
                        style: T.display(17, valid ? tint : p.foreground),
                      ),
                    ),
                    if (!valid) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        'Add age, height, weight and sex in Settings.',
                        key: const ValueKey<String>('strength-lock-reason'),
                        style: T.label(6.2, p.slateMuted, spacing: 0.4),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (valid)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      '${placement.index.round()}',
                      style: T.number(16, tint),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      placement.nextTier == null
                          ? 'TOP TIER'
                          : 'TO ${placement.nextTier!.label.toUpperCase()}',
                      style: T.label(6.2, p.slateMuted, spacing: 0.8),
                    ),
                  ],
                )
              else
                TextButton(
                  key: const ValueKey<String>('strength-profile-open'),
                  onPressed: onOpenSettings,
                  child: Text(
                    'OPEN SETTINGS',
                    style: T.label(7.5, p.primary, spacing: 1.1),
                  ),
                ),
            ],
          ),
          if (valid) ...<Widget>[
            const SizedBox(height: 9),
            TierProgressBar(
              progress: placement.progress,
              color: tint,
              height: 4,
            ),
            const SizedBox(height: 7),
            Row(
              children: <Widget>[
                Text(
                  '${report.muscles.where((MuscleStrength muscle) => muscle.hasData).length} OF ${report.muscles.length} MUSCLES RANKED',
                  style: T.label(6.2, p.slateMuted, spacing: 0.8),
                ),
                const Spacer(),
                Text(
                  'AVERAGE INDEX ${report.overallIndex.round()}',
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

class _MuscleGrid extends StatelessWidget {
  const _MuscleGrid({
    required this.muscles,
    required this.sex,
    required this.validProfile,
    required this.unit,
    required this.onTap,
    required this.onAddPr,
  });

  final List<MuscleStrength> muscles;
  final String sex;
  final bool validProfile;
  final String unit;
  final ValueChanged<MuscleStrength> onTap;
  final VoidCallback onAddPr;

  @override
  Widget build(BuildContext context) {
    const double gap = 10;
    const double tileHeight = 118;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = (constraints.maxWidth - gap) / 2;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              spacing: gap,
              runSpacing: gap,
              children: <Widget>[
                for (final MuscleStrength muscle in muscles)
                  SizedBox(
                    width: width,
                    height: tileHeight,
                    child: _MuscleTile(
                      key: ValueKey<String>(
                        'strength-muscle-${muscle.muscleId}',
                      ),
                      muscle: muscle,
                      sex: sex,
                      validProfile: validProfile,
                      unit: unit,
                      onTap: () => onTap(muscle),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: gap),
            SizedBox(height: 56, child: _AddPrStrip(onTap: onAddPr)),
          ],
        );
      },
    );
  }
}

class _MuscleTile extends StatefulWidget {
  const _MuscleTile({
    super.key,
    required this.muscle,
    required this.sex,
    required this.validProfile,
    required this.unit,
    required this.onTap,
  });

  final MuscleStrength muscle;
  final String sex;
  final bool validProfile;
  final String unit;
  final VoidCallback onTap;

  @override
  State<_MuscleTile> createState() => _MuscleTileState();
}

class _MuscleTileState extends State<_MuscleTile> {
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final MuscleStrength muscle = widget.muscle;
    final bool ranked = widget.validProfile && muscle.hasData;
    final Color tint = widget.validProfile
        ? tierColor(muscle.placement.tier.id)
        : p.slateMuted;
    final String tierLabel = !widget.validProfile
        ? 'LOCKED'
        : ranked
            ? muscle.placement.label.toUpperCase()
            : 'NOT RANKED';
    final String best = muscle.hasData
        ? '${formatWeight(muscle.lift.bestWeightKg, widget.unit)} × ${muscle.lift.bestReps}'
        : widget.validProfile
            ? 'NO SET YET'
            : 'BODY DATA NEEDED';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: widget.onTap,
        onHighlightChanged: (bool value) {
          if (_pressed != value) setState(() => _pressed = value);
        },
        onFocusChange: (bool value) {
          if (_focused != value) setState(() => _focused = value);
        },
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.fromLTRB(11, 11, 11, 10),
            decoration: BoxDecoration(
              color: p.isDark
                  ? p.subCard.withValues(alpha: 0.7)
                  : Colors.white.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _focused
                    ? p.primary
                    : tint.withValues(alpha: ranked ? 0.28 : 0.14),
                width: _focused ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Center(
                        child: MuscleGlyph(
                          muscleId: muscle.muscleId,
                          sex: widget.sex,
                          color: tint,
                          size: 84,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                // The tenth tile narrows the text column on a
                                // 360 px screen: shrink the label instead of
                                // cutting it to "HAMSTRIN-".
                                Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      muscle.label.toUpperCase(),
                                      maxLines: 1,
                                      style: T.label(
                                        8.2,
                                        p.foreground,
                                        spacing: 0.9,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${muscle.index.round()}',
                                  style: T.number(
                                    19,
                                    widget.validProfile
                                        ? p.foreground
                                        : p.slateMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              muscle.lift.standard.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.label(6.6, p.slateMuted, spacing: 0.4),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              best,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.label(
                                6.6,
                                ranked ? p.slateSecondary : p.slateMuted,
                                spacing: 0.4,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              tierLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.label(6.2, tint, spacing: 0.5),
                            ),
                            const SizedBox(height: 4),
                            TierProgressBar(
                              progress: widget.validProfile
                                  ? muscle.placement.progress
                                  : 0,
                              color: tint,
                              height: 3,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The way in to a PR: one thin strip across both columns under the tiles.
///
/// It used to be a full tile, which wasted a whole card and pushed the last
/// muscle out of the grid. As a strip it closes the grid instead.
class _AddPrStrip extends StatelessWidget {
  const _AddPrStrip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey<String>('strength-add-lift'),
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: p.primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.primary.withValues(alpha: 0.30)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Row(
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: p.primary.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Icon(Icons.add_rounded, size: 17, color: p.primary),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'ADD A PR',
                      style: T.label(8.2, p.primary, spacing: 1.2),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'YOUR BEST SET FOR ANY MUSCLE',
                      style: T.label(6.4, p.slateMuted, spacing: 0.8),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 16, color: p.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfilePrompt extends StatelessWidget {
  const _ProfilePrompt({required this.profile, required this.onOpenSettings});

  final StrengthProfile profile;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      key: const ValueKey<String>('strength-profile-prompt'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.info_outline_rounded, size: 17, color: p.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              strengthProfilePrompt(profile),
              style: T.body(11.5, p.slateSecondary, height: 1.45),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onOpenSettings,
            child: Text('SETTINGS', style: T.label(8, p.primary, spacing: 1.1)),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.icon,
    required this.label,
    required this.hint,
  });

  final IconData icon;
  final String label;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Row(
      children: <Widget>[
        Icon(icon, size: 13, color: p.slateMuted),
        const SizedBox(width: 6),
        Text(label, style: T.label(9, p.foreground, spacing: 1.7)),
        const Spacer(),
        Text(hint, style: T.label(6.4, p.slateMuted, spacing: 1)),
      ],
    );
  }
}

class _RankMark {
  const _RankMark(this.placement, this.subject);

  final TierPlacement placement;
  final String subject;

  int get ordinal => placement.tierIndex * 10 + placement.subLevel;
}

class _UnrankedMuscleSheet extends StatelessWidget {
  const _UnrankedMuscleSheet({required this.muscleId});

  final String muscleId;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final String label = muscleLabelOf(muscleId);
    return SheetFrame(
      title: label,
      subtitle: 'No strength standard yet',
      onClose: () => Navigator.of(context).pop(),
      child: Text(
        'THE RANKING SYSTEM COVERS ${kRankedMuscleIds.length} MUSCLES WITH '
        'ONE REFERENCE LIFT EACH. '
        '$label HAS NO REFERENCE LIFT YET, SO IT STAYS NEUTRAL ON THE BODY.',
        style: T.label(8, p.slateMuted, spacing: 1.1).copyWith(height: 1.7),
      ),
    );
  }
}
