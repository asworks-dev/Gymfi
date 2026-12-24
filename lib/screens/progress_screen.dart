// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/goal_phase.dart';
import '../models/progress_photo.dart';
import '../models/weight_entry.dart';
import '../sheets/day_detail_sheet.dart';
import '../sheets/goal_sheet.dart';
import '../sheets/progress_share_sheet.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/goal_phases.dart';
import '../util/progress_labels.dart';
import '../util/units.dart';
import '../util/weight_range.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/progress_photo_image.dart';
import '../widgets/stats_ui.dart';
import '../widgets/weight_trend.dart';
import 'photo_viewer.dart';
import 'progress_gallery.dart';
import 'settings_screen.dart';

/// The Stats page from the reference: the goal you picked and how far you have
/// moved, your progress photos with a date search, the gallery door, the weight
/// trend and the field that logs a weight.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  final TextEditingController _weight = TextEditingController();
  final TextEditingController _search = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  String _query = '';
  WeightPeriod _period = WeightPeriod.all;

  @override
  void dispose() {
    _weight.dispose();
    _search.dispose();
    super.dispose();
  }

  void _addWeight() {
    final double? value = double.tryParse(
      _weight.text.trim().replaceAll(',', '.'),
    );
    if (value == null || value <= 0) {
      showToast(context, 'Enter a weight first');
      return;
    }
    final AppState state = AppScope.read(context);
    final bool hadToday =
        state.weightForDateKey(dateKeyOf(DateTime.now())) != null;
    state.addWeight(value, state.settings.unit);
    _weight.clear();
    FocusScope.of(context).unfocus();
    showToast(
      context,
      hadToday ? 'Today’s weight updated' : 'Weight saved for today',
    );
  }

  Future<void> _pickPhoto() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        imageQuality: 80,
      );
      if (file == null) return;
      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;
      await AppScope.read(context).addPhoto(bytes);
      if (!mounted) return;
      showToast(context, 'Progress photo added');
    } catch (_) {
      if (!mounted) return;
      showToast(context, 'Could not add that image');
    }
  }

  Future<void> _changeGoal() async {
    final AppState state = AppScope.read(context);
    final String? goal = await showGoalSheet(
      context,
      selected: state.settings.goal,
    );
    if (goal == null || !mounted) return;
    state.changeGoal(goal);
  }

  void _openGallery() {
    Navigator.of(context)
        .push(statsPageRoute<void>(const ProgressGalleryPage()));
  }

  void _openPhoto(List<ProgressPhoto> photos, int index) {
    Navigator.of(context).push(
      statsPageRoute<void>(
        PhotoViewerPage(
          photoIds: <String>[
            for (final ProgressPhoto photo in photos) photo.id,
          ],
          initialIndex: index,
        ),
      ),
    );
  }

  void _togglePhotos() {
    final AppState state = AppScope.read(context);
    state.saveSettings(
      state.settings.copyWith(photosCollapsed: !state.settings.photosCollapsed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;
    final String unit = state.settings.unit;
    final List<WeightEntry> weights = state.weightsOldestFirst;
    final List<GoalPhase> phases = state.goalPhases;
    final List<GoalPhaseSpan> spans = goalPhaseSpans(weights, phases);
    final GoalPhaseSpan currentPhase = spans.last;
    final String goal = currentPhase.phase.goal;
    final List<WeightEntry> phaseWeights = currentPhase.weights;
    final List<WeightEntry> chartWeights = weightsForPeriod(weights, _period);
    final List<GoalPhaseSpan> chartSpans = goalPhaseSpans(
      chartWeights,
      phases,
    );
    final bool multiPhase = phases.length > 1;
    final bool photosCollapsed = state.settings.photosCollapsed;
    final bool reduceMotion = MediaQuery.of(context).disableAnimations;
    final List<ProgressPhoto> photos = state.photosNewestFirst;
    final List<ProgressPhoto> shown = _query.trim().isEmpty
        ? photos
        : photos
              .where(
                (ProgressPhoto photo) => dateMatchesQuery(photo.date, _query),
              )
              .toList(growable: false);

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 32),
      child: CenteredBody(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Progress',
                    style: T.display(26, p.foreground, spacing: -0.9),
                  ),
                ),
                StatsPill(
                  key: const ValueKey<String>('units-pill'),
                  label: unit,
                  soft: false,
                  tooltip: unit == 'kg' ? 'Units: kilograms' : 'Units: pounds',
                  onTap: () => Navigator.of(context).push(settingsPageRoute()),
                ),
                const SizedBox(width: 8),
                RoundIconButton(
                  key: const ValueKey<String>('share-progress'),
                  icon: Icons.ios_share_rounded,
                  iconSize: 18,
                  size: 40,
                  radius: 20,
                  background: statsInset(p),
                  color: p.primary,
                  border: false,
                  tooltip: 'Share your progress',
                  onTap: () => showProgressShareSheet(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            StatsCard(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: p.primary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        _goalIcon(goal),
                        size: 22,
                        color: p.onPrimary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const StatsLabel('Your goal'),
                          const SizedBox(height: 3),
                          Text(
                            goalLabel(goal),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.title(18, p.foreground, spacing: -0.3),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    StatsPill(
                      key: const ValueKey<String>('goal-change'),
                      label: 'Change',
                      onTap: _changeGoal,
                      tooltip: 'Change your goal',
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    StatsLabel(
                      phaseWeights.isEmpty
                          ? phaseSinceLabel(currentPhase.phase)
                          : progressSinceLabel(phaseWeights),
                    ),
                    const SizedBox(height: 2),
                    if (weights.isEmpty)
                      Text(
                        'No weigh-ins yet',
                        style: T.title(22, p.primary, spacing: -0.4),
                      )
                    else
                      Text(
                        phaseWeights.isEmpty
                            ? '—'
                            : progressChangeLabel(phaseWeights, unit),
                        style: T.display(52, p.primary, spacing: -1.8),
                      ),
                    if (weights.isEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        'LOG A WEIGHT TO START THE TREND',
                        style: T.label(8.5, p.slateMuted, spacing: 1.1),
                      ),
                    ] else if (phaseWeights.isEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        'NO WEIGH-INS IN THIS PHASE YET',
                        style: T.label(8.5, p.slateMuted, spacing: 1.1),
                      ),
                    ],
                    if (multiPhase) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        phaseMetaLabel(currentPhase, phases.length),
                        style: T.label(8.5, p.slateMuted, spacing: 1.1),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'ALL TIME ${progressChangeLabel(weights, unit)}',
                        style: T.label(8.5, p.slateMuted, spacing: 1.1),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (photos.isNotEmpty)
              _PhotoSectionHeader(
                count: photos.length,
                collapsed: photosCollapsed,
                onTap: _togglePhotos,
              ),
            AnimatedSize(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: photos.isEmpty || !photosCollapsed
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (photos.isNotEmpty) const SizedBox(height: 8),
                        StatsSearchField(
                          key: const ValueKey<String>('photo-search'),
                          controller: _search,
                          hint: 'Search a date, e.g. Dec 11',
                          onChanged: (String value) =>
                              setState(() => _query = value),
                        ),
                        const SizedBox(height: 12),
                        if (photos.isEmpty)
                          const _NoPhotos()
                        else if (shown.isEmpty)
                          const _NoPhotos(hasQuery: true)
                        else
                          _PhotoStrip(
                            photos: shown,
                            onTap: (int index) => _openPhoto(shown, index),
                          ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: DashedBorder(
                                color: p.primary.withValues(alpha: 0.45),
                                radius: 18,
                                height: 44,
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    key: const ValueKey<String>(
                                      'add-progress-photo',
                                    ),
                                    borderRadius: BorderRadius.circular(18),
                                    onTap: _pickPhoto,
                                    child: Center(
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Icon(
                                            Icons.add_rounded,
                                            size: 18,
                                            color: p.primary,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Add progress photo',
                                            style: T.label(
                                              13,
                                              p.primary,
                                              spacing: 0,
                                              weight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            RoundIconButton(
                              key: const ValueKey<String>(
                                'open-progress-gallery',
                              ),
                              icon: Icons.photo_library_outlined,
                              iconSize: 20,
                              size: 44,
                              radius: 14,
                              background: p.primary,
                              color: p.onPrimary,
                              border: false,
                              tooltip: 'Open photo gallery',
                              onTap: _openGallery,
                            ),
                          ],
                        ),
                      ],
                    )
                  : const SizedBox(width: double.infinity, height: 0),
            ),
            const SizedBox(height: 14),
            StatsCard(
              gap: 10,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(child: StatsLabel('Weight trend')),
                    if (weights.isNotEmpty)
                      Text(
                        'TAP A POINT',
                        style: T.label(9, p.slateMuted, spacing: 1.1),
                      ),
                  ],
                ),
                if (weights.isNotEmpty) ...<Widget>[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final WeightPeriod period in WeightPeriod.values)
                        ChipButton(
                          key: ValueKey<String>('trend-period-${period.name}'),
                          label: period.label,
                          active: _period == period,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          onTap: () => setState(() => _period = period),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                if (weights.isEmpty)
                  const _NoTrend()
                else if (chartWeights.isEmpty)
                  const _NoTrend(text: 'NO WEIGH-INS IN THIS PERIOD')
                else
                  WeightTrend(
                    entries: chartWeights,
                    unit: unit,
                    phaseMarks: <TrendPhaseMark>[
                      for (final PhaseBreak mark
                          in phaseBreaks(chartWeights, chartSpans))
                        TrendPhaseMark(
                          index: mark.weightIndex,
                          label: mark.label,
                        ),
                    ],
                    onOpenDay: (WeightEntry entry) => showAppSheet<void>(
                      context: context,
                      builder: (BuildContext _) =>
                          DayDetailSheet(dateKey: entry.date, unit: unit),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: AppField(
                      key: const ValueKey<String>('weight-field'),
                      controller: _weight,
                      hint: '00.0',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onSubmitted: (String _) => _addWeight(),
                      fontSize: 16,
                      radius: 18,
                      fillColor: statsSurface(p),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      suffix: Padding(
                        padding: const EdgeInsets.only(right: 14),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            unit.toUpperCase(),
                            style: T.label(11, p.slateMuted, spacing: 0.6),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 104,
                  child: PrimaryButton(
                    key: const ValueKey<String>('weight-add'),
                    label: 'Add',
                    height: 52,
                    radius: 18,
                    fontSize: 11,
                    spacing: 1,
                    onPressed: _addWeight,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'ONE WEIGH-IN PER DAY. ADDING AGAIN REPLACES TODAY’S.',
              textAlign: TextAlign.center,
              style: T.label(8, p.slateMuted, spacing: 1.1),
            ),
            const SizedBox(height: 14),
            Text(
              'PROGRESS PHOTOS STAY ON THIS DEVICE. BACK UP FROM SETTINGS TO MOVE THEM.',
              textAlign: TextAlign.center,
              style: T
                  .label(8, p.slateMuted, spacing: 1.1)
                  .copyWith(height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}

IconData _goalIcon(String goal) => switch (goal) {
  'lose' => Icons.south_rounded,
  'build' => Icons.north_rounded,
  'recomp' => Icons.swap_vert_rounded,
  _ => Icons.monitor_weight_outlined,
};

/// The small header that opens and closes the photo section. The whole row is
/// the target, so hiding the photos takes one tap.
class _PhotoSectionHeader extends StatelessWidget {
  const _PhotoSectionHeader({
    required this.count,
    required this.collapsed,
    required this.onTap,
  });

  final int count;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Semantics(
      button: true,
      label: collapsed ? 'Show progress photos' : 'Hide progress photos',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey<String>('photo-section-toggle'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Row(
              children: <Widget>[
                const Expanded(child: StatsLabel('Progress photos')),
                Text(
                  '$count',
                  style: T.label(
                    9,
                    p.slateMuted,
                    spacing: 1.1,
                    weight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 6),
                AnimatedRotation(
                  turns: collapsed ? 0 : 0.5,
                  duration: MediaQuery.of(context).disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    Icons.expand_more_rounded,
                    size: 18,
                    color: p.slateMuted,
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

class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip({required this.photos, required this.onTap});

  final List<ProgressPhoto> photos;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double itemWidth = (constraints.maxWidth - 12) / 2;
        final double imageHeight = itemWidth * 4 / 3;
        return SizedBox(
          height: imageHeight + 26,
          child: ScrollConfiguration(
            behavior: const StatsDragScrollBehavior(),
            child: ListView.separated(
              key: const ValueKey<String>('photo-strip'),
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.zero,
              itemCount: photos.length,
              separatorBuilder: (BuildContext context, int index) =>
                  const SizedBox(width: 12),
              itemBuilder: (BuildContext context, int index) {
                final ProgressPhoto photo = photos[index];
                return SizedBox(
                  width: itemWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Semantics(
                        button: true,
                        label:
                            'Progress photo, ${photoDateLabel(parseDateKey(photo.date))}',
                        child: GestureDetector(
                          key: ValueKey<String>('photo-tile-${photo.id}'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onTap(index),
                          child: SizedBox(
                            height: imageHeight,
                            child: ProgressPhotoImage(photo: photo, radius: 20),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        photoDateLabel(parseDateKey(photo.date)).toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: T.label(
                          12,
                          p.slateSecondary,
                          spacing: 0.2,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _NoPhotos extends StatelessWidget {
  const _NoPhotos({this.hasQuery = false});

  final bool hasQuery;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return DashedBorder(
      color: statsLine(p),
      radius: 20,
      height: 148,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              hasQuery ? Icons.search_off_rounded : Icons.photo_camera_outlined,
              size: 30,
              color: p.foreground.withValues(alpha: 0.14),
            ),
            const SizedBox(height: 10),
            Text(
              hasQuery ? 'NO PHOTOS ON THAT DATE' : 'NO PHOTOS YET',
              style: T.label(9, p.slateMuted, spacing: 1.3),
            ),
            if (!hasQuery) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                'ADD YOUR FIRST SHOT BELOW',
                style: T.label(8, p.slateMuted, spacing: 1.1),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NoTrend extends StatelessWidget {
  const _NoTrend({this.text = 'LOG YOUR FIRST WEIGH-IN'});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return DashedBorder(
      color: statsLine(p),
      radius: 18,
      height: 150,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.show_chart_rounded,
              size: 30,
              color: p.foreground.withValues(alpha: 0.14),
            ),
            const SizedBox(height: 10),
            Text(
              text,
              style: T.label(9, p.slateMuted, spacing: 1.3),
            ),
          ],
        ),
      ),
    );
  }
}
