// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/exercise_catalog.dart';
import '../models/catalog_exercise.dart';
import '../models/manual_lift.dart';
import '../sheets/log_lift_sheet.dart';
import '../sheets/rank_guide_sheet.dart';
import '../state/app_state.dart';
import '../strength/manual_prs.dart';
import '../strength/profile_adapter.dart';
import '../strength/ranking.dart';
import '../strength/standards.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/units.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/confirm_sheet.dart';
import '../widgets/muscle_glyph.dart';
import '../widgets/tier_medal.dart';
import '../widgets/tier_style.dart';

/// Returns `'add'` when the footer asked to log a PR.
Future<String?> showMuscleRankSheet(BuildContext context, String muscleId) =>
    showAppSheet<String>(
      context: context,
      builder: (BuildContext _) => MuscleRankSheet(muscleId: muscleId),
    );

/// One muscle's rank: where it sits on the tier ladder, what that tier means,
/// the best set behind it, the PRs you added, and the exercises that train it.
class MuscleRankSheet extends StatelessWidget {
  const MuscleRankSheet({super.key, required this.muscleId});

  final String muscleId;

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;
    final StrengthProfile profile = strengthProfileFrom(state.settings);
    final StrengthReport report = buildStrengthReport(
      profile: profile,
      logs: state.workoutLogs,
      manualLifts: state.manualLifts,
    );
    final MuscleStrength muscle = report.muscleById(muscleId);
    final TierPlacement placement = muscle.placement;
    final Color tint = tierColor(placement.tier.id);
    final String unit = state.settings.unit;
    final int reps = muscle.lift.hasData ? muscle.lift.bestReps : 5;
    final List<ManualLift> prs = manualLiftsForMuscle(
      state.manualLifts,
      muscle.muscleId,
    );

    return SheetFrame(
      title: muscle.label,
      subtitle: '${muscle.lift.standard.name} standard',
      onClose: () => Navigator.of(context).pop(),
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: tint.withValues(alpha: profile.isValid ? 0.16 : 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: tint.withValues(alpha: profile.isValid ? 0.3 : 0.16),
          ),
        ),
        child: Center(
          child: MuscleGlyph(
            muscleId: muscle.muscleId,
            sex: profile.sex,
            color: tint,
            size: 38,
          ),
        ),
      ),
      footer: PrimaryButton(
        key: const ValueKey<String>('muscle-add-lift'),
        label: 'Add a PR for the ${muscle.label}',
        height: 52,
        fontSize: 10,
        onPressed: () => Navigator.of(context).pop('add'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              // The medal this body part has earned.
              TierMedal(
                key: const ValueKey<String>('muscle-medal'),
                tierId: profile.isValid ? placement.tier.id : 'untrained',
                size: 84,
                dim: !profile.isValid,
                glow: profile.isValid && tierGlows(placement.tier.id),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      profile.isValid ? placement.label : 'Rank locked',
                      style: T.display(
                        22,
                        profile.isValid ? tint : p.foreground,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      profile.isValid
                          ? 'INDEX ${muscle.index.round()}'
                          : strengthProfilePrompt(profile).toUpperCase(),
                      style: T
                          .label(7.5, p.slateMuted, spacing: 1.1)
                          .copyWith(height: 1.5),
                    ),
                    if (profile.isValid) ...<Widget>[
                      const SizedBox(height: 10),
                      TierProgressBar(
                        progress: placement.progress,
                        color: tint,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        placement.nextTier == null
                            ? 'TOP TIER REACHED'
                            : '${(placement.progress * 100).round()}% TO ${placement.nextTier!.label.toUpperCase()}',
                        style: T.label(7, p.slateMuted, spacing: 1.1),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          TierLadder(
            tierIndex: profile.isValid ? placement.tierIndex : -1,
            medalSize: 28,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 14),
            decoration: BoxDecoration(
              color: tint.withValues(alpha: p.isDark ? 0.14 : 0.07),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: tint.withValues(alpha: 0.22)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.auto_stories_rounded, size: 13, color: tint),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'WHAT ${placement.tier.label.toUpperCase()} MEANS',
                        style: T.label(7.2, tint, spacing: 1.2),
                      ),
                    ),
                    InkWell(
                      key: const ValueKey<String>('muscle-all-tiers'),
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => showRankGuideSheet(
                        context,
                        currentIndex: profile.isValid
                            ? placement.tierIndex
                            : -1,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              'ALL TIERS',
                              style: T.label(7, tint, spacing: 1),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 13,
                              color: tint,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  tierMeaning(placement.tier.id),
                  style: T.body(12, p.slateSecondary, height: 1.55),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _InfoTile(
            label: placement.nextStepIndex == null
                ? 'NEXT RANK'
                : 'FOR ${muscle.nextRankLabel.toUpperCase()}',
            value: placement.nextStepIndex == null
                ? '—'
                : '${formatWeight(muscle.nextWeightKg, unit)} × $reps',
            hint: placement.nextStepIndex == null
                ? 'No rank above this one.'
                : 'AT YOUR USUAL $reps REPS',
          ),
          const SizedBox(height: 10),
          _InfoTile(
            label: 'BEST LIFT',
            value: muscle.lift.hasData
                ? '${formatWeight(muscle.lift.bestWeightKg, unit)} × ${muscle.lift.bestReps}'
                : '—',
            hint: muscle.lift.hasData
                ? 'EST. 1RM ${formatWeight(muscle.lift.bestOneRepMaxKg, unit)}'
                : muscle.fromCarry
                ? 'FROM BICEP, TRICEP AND PULL WORK'
                : 'NO ${muscle.lift.standard.name.toUpperCase()} YET',
          ),
          const SizedBox(height: 10),
          _InfoTile(
            label: 'HISTORY',
            value:
                '${muscle.lift.sessions} SESSION${muscle.lift.sessions == 1 ? '' : 'S'}',
            hint: <String>[
              if (prs.isNotEmpty)
                '${prs.length} PR${prs.length == 1 ? '' : 'S'} ADDED',
              if (muscle.lift.bestDate.isNotEmpty)
                'BEST ${shortDate(parseDateKey(muscle.lift.bestDate)).toUpperCase()}',
              if (!muscle.lift.hasData) 'NOTHING LOGGED YET',
            ].join(' · '),
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Icon(Icons.bookmark_added_rounded, size: 13, color: p.slateMuted),
              const SizedBox(width: 6),
              Text(
                'PRS YOU ADDED',
                style: T.label(8, p.foreground, spacing: 1.5),
              ),
              const Spacer(),
              Text(
                '${prs.length}',
                style: T.label(7, p.slateMuted, spacing: 0.6),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'THE BIN REMOVES A PR YOU ADDED.',
            style: T.label(6.5, p.slateMuted, spacing: 0.9),
          ),
          const SizedBox(height: 8),
          if (prs.isEmpty)
            Text(
              'NONE YET. ANY EXERCISE YOU TRAIN CAN HAVE ITS OWN PR.',
              style: T
                  .label(7.2, p.slateMuted, spacing: 1)
                  .copyWith(height: 1.6),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: p.subCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.hairline),
              ),
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < prs.length; i++) ...<Widget>[
                    if (i > 0) Container(height: 1, color: p.hairline),
                    _PrRow(pr: prs[i], unit: unit, tint: tint),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Icon(Icons.fitness_center_rounded, size: 13, color: p.slateMuted),
              const SizedBox(width: 6),
              Text(
                'EXERCISES FOR ${muscle.label.toUpperCase()}',
                key: ValueKey<String>('muscle-exercises-${muscle.muscleId}'),
                style: T.label(8, p.foreground, spacing: 1.5),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _MuscleExerciseChips(
            muscleId: muscle.muscleId,
            standardName: muscle.lift.standard.name,
            tint: tint,
          ),
          const SizedBox(height: 14),
          Text(
            muscle.muscleId == 'forearm'
                ? 'WRIST CURLS SET THIS RANK. BICEP, TRICEP, ROW AND DEADLIFT '
                      'WORK ALSO CARRY A PART OF THEIR STRENGTH INTO IT.'
                : 'THE RANK COMES FROM THE ${muscle.lift.standard.name.toUpperCase()} ONLY. '
                      'OTHER PRS STAY IN THIS HISTORY.',
            style: T.label(7, p.slateMuted, spacing: 1.1).copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }
}

/// The explanatory copy for a tier, kept next to the index rule.
String tierMeaning(String tierId) {
  for (final StrengthTier tier in kStrengthTiers) {
    if (tier.id == tierId) return tier.meaning;
  }
  return '';
}

/// Library exercises whose primary muscle is this one, as tappable pills that
/// open the PR sheet on that exercise.
class _MuscleExerciseChips extends StatefulWidget {
  const _MuscleExerciseChips({
    required this.muscleId,
    required this.standardName,
    required this.tint,
  });

  final String muscleId;
  final String standardName;
  final Color tint;

  @override
  State<_MuscleExerciseChips> createState() => _MuscleExerciseChipsState();
}

class _MuscleExerciseChipsState extends State<_MuscleExerciseChips> {
  List<CatalogExercise> _library = ExerciseCatalog.loaded;

  @override
  void initState() {
    super.initState();
    if (_library.isEmpty) {
      ExerciseCatalog.load().then((List<CatalogExercise> list) {
        if (mounted) setState(() => _library = list);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    final List<CatalogExercise> list = <CatalogExercise>[
      ...state.customExercises,
      ..._library,
    ].where((CatalogExercise e) => e.primary == widget.muscleId).toList();
    final Map<String, bool> ranked = <String, bool>{
      for (final CatalogExercise exercise in list)
        exercise.id: liftForExerciseName(exercise.name) != null,
    };
    list.sort((CatalogExercise a, CatalogExercise b) {
      final bool ra = ranked[a.id] ?? false;
      final bool rb = ranked[b.id] ?? false;
      if (ra != rb) return ra ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    if (list.isEmpty) {
      return Text(
        'NO EXERCISES FOR THIS MUSCLE YET.',
        style: T.label(7, p.slateMuted, spacing: 1).copyWith(height: 1.6),
      );
    }
    final List<CatalogExercise> shown = list.take(8).toList(growable: false);
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: <Widget>[
        for (final CatalogExercise exercise in shown)
          _ExercisePill(
            key: ValueKey<String>('muscle-exercise-${exercise.id}'),
            label: exercise.name,
            tint: widget.tint,
            onTap: () => showLogLiftSheet(context, exercise: exercise),
          ),
        if (list.length > shown.length)
          _ExercisePill(
            key: const ValueKey<String>('muscle-exercise-more'),
            label: '+${list.length - shown.length} more',
            tint: widget.tint,
            onTap: () => showLogLiftSheet(context, muscleId: widget.muscleId),
          ),
      ],
    );
  }
}

class _ExercisePill extends StatelessWidget {
  const _ExercisePill({
    super.key,
    required this.label,
    required this.tint,
    required this.onTap,
  });

  final String label;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.fromLTRB(11, 8, 12, 8),
          decoration: BoxDecoration(
            color: p.isDark ? p.subCard : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: p.hairline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.add_rounded, size: 12, color: tint),
              const SizedBox(width: 5),
              Text(label, style: T.label(8, p.slateSecondary, spacing: 0.4)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrRow extends StatelessWidget {
  const _PrRow({required this.pr, required this.unit, required this.tint});

  final ManualLift pr;
  final String unit;
  final Color tint;

  Future<void> _remove(BuildContext context) async {
    final bool remove = await showConfirmSheet(
      context,
      title: 'Remove this PR?',
      message: manualLiftRanks(pr)
          ? '${manualLiftName(pr)} at ${formatWeight(pr.weightKg, unit)} × ${pr.reps} '
                'comes off your PR list. The rank goes back to your next best set.'
          : '${manualLiftName(pr)} at ${formatWeight(pr.weightKg, unit)} × ${pr.reps} '
                'comes off your PR list. This exercise is history only, so your '
                'muscle rank does not change.',
      confirmLabel: 'Remove PR',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (!remove || !context.mounted) return;
    AppScope.read(context).deleteManualLift(pr.id);
    showToast(context, 'PR removed');
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final bool ranks = manualLiftRanks(pr);
    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 6, 6, 6),
      child: Row(
        children: <Widget>[
          Icon(
            ranks ? Icons.workspace_premium_rounded : Icons.bookmark_rounded,
            size: 13,
            color: ranks ? tint : p.slateMuted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  manualLiftName(pr),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.title(11.5, p.foreground),
                ),
                const SizedBox(height: 2),
                Text(
                  '${longDate(parseDateKey(pr.date)).toUpperCase()}'
                  '${ranks ? ' · SETS RANK' : ' · HISTORY'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.label(6.4, p.slateMuted, spacing: 0.7),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${formatWeight(pr.weightKg, unit)} × ${pr.reps}',
            style: T.title(12, p.foreground),
          ),
          const SizedBox(width: 2),
          Tooltip(
            message: 'Remove this PR',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: ValueKey<String>('pr-delete-${pr.id}'),
                borderRadius: BorderRadius.circular(10),
                onTap: () => _remove(context),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Icon(
                    Icons.delete_outline_rounded,
                    size: 16,
                    color: p.danger,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.label,
    required this.value,
    required this.hint,
  });

  final String label;
  final String value;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: p.subCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.hairline),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: T.label(7.5, p.slateMuted, spacing: 1.3)),
                const SizedBox(height: 5),
                Text(value, style: T.title(16, p.foreground)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Text(
              hint,
              textAlign: TextAlign.right,
              style: T
                  .label(6.8, p.slateMuted, spacing: 0.9)
                  .copyWith(height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}
