// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import '../app.dart';
import '../models/progress_photo.dart';
import '../models/weight_entry.dart';
import '../screens/progress_gallery.dart';
import '../state/app_state.dart';
import '../services/file_save.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/goal_phases.dart';
import '../util/profile_photo.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/progress_share_card.dart';
import '../widgets/stats_ui.dart';

/// What the share image holds: the trend alone, or the trend with the first
/// and latest progress photos under it.
enum ProgressShareMode { trend, photos }

Future<void> showProgressShareSheet(BuildContext context) => showAppSheet<void>(
  context: context,
  builder: (BuildContext _) => const ProgressShareSheet(),
);

/// Builds a PNG of the weight trend, with or without progress photos, and
/// saves it through the same platform picker the rank cards use.
class ProgressShareSheet extends StatefulWidget {
  const ProgressShareSheet({super.key});

  @override
  State<ProgressShareSheet> createState() => _ProgressShareSheetState();
}

class _ProgressShareSheetState extends State<ProgressShareSheet> {
  final GlobalKey _cardKey = GlobalKey();

  /// Overrides for the two photo slots. Null means the default: the first
  /// photo in the range, and the latest one.
  String? _firstId;
  String? _lastId;

  /// The phase whose weigh-ins the card shows. Null means the current phase,
  /// which is also the default.
  String? _phaseId;

  /// True when the card shows every weigh-in, across every phase.
  bool _allTime = false;

  ProgressShareMode _mode = ProgressShareMode.trend;
  bool _busy = false;
  String? _message;

  List<GoalPhaseSpan> _spans(AppState state) =>
      goalPhaseSpans(state.weightsOldestFirst, state.goalPhases);

  /// The chosen phase, or null for all time.
  GoalPhaseSpan? _span(List<GoalPhaseSpan> spans) {
    if (_allTime) return null;
    final String id = _phaseId ?? spans.last.phase.id;
    for (final GoalPhaseSpan span in spans) {
      if (span.phase.id == id) return span;
    }
    return spans.last;
  }

  List<WeightEntry> _weightsFor(AppState state, List<GoalPhaseSpan> spans) {
    final GoalPhaseSpan? span = _span(spans);
    return span == null ? state.weightsOldestFirst : span.weights;
  }

  /// Photos inside the chosen range. A phase owns the days from its start up
  /// to the next phase's start; the current phase runs to today.
  List<ProgressPhoto> _photosInRange(AppState state, List<GoalPhaseSpan> spans) {
    final GoalPhaseSpan? span = _span(spans);
    final List<ProgressPhoto> newest = state.photosNewestFirst;
    if (span == null) return newest;
    final String? end = span.endDate;
    return newest
        .where(
          (ProgressPhoto photo) =>
              photo.date.compareTo(span.phase.startDate) >= 0 &&
              (end == null || photo.date.compareTo(end) < 0),
        )
        .toList(growable: false);
  }

  List<ProgressPhoto> _photosFor(
    AppState state,
    List<GoalPhaseSpan> spans,
    ProgressShareMode mode,
  ) {
    if (mode == ProgressShareMode.trend) return const <ProgressPhoto>[];
    final List<ProgressPhoto> newest = _photosInRange(state, spans);
    if (newest.isEmpty) return const <ProgressPhoto>[];
    final Map<String, ProgressPhoto> byId = <String, ProgressPhoto>{
      for (final ProgressPhoto photo in newest) photo.id: photo,
    };
    final ProgressPhoto first =
        (_firstId == null ? null : byId[_firstId]) ?? newest.last;
    final ProgressPhoto last =
        (_lastId == null ? null : byId[_lastId]) ?? newest.first;
    if (newest.length == 1) return <ProgressPhoto>[first];
    return <ProgressPhoto>[first, last];
  }

  void _setMode(ProgressShareMode mode) {
    setState(() {
      _mode = mode;
      _message = null;
    });
  }

  /// Switches the range. A different phase has different photos, so the two
  /// slots go back to their defaults.
  void _setRange({String? phaseId, bool allTime = false}) {
    setState(() {
      _phaseId = phaseId;
      _allTime = allTime;
      _firstId = null;
      _lastId = null;
      _message = null;
    });
  }

  /// Sends the user to the app's photo gallery to choose the photo for one
  /// slot. The gallery returns the photo; the card preview updates at once.
  Future<void> _pick(int slot) async {
    final AppState state = AppScope.read(context);
    final List<GoalPhaseSpan> spans = _spans(state);
    if (_photosInRange(state, spans).length < 2) return;
    final ProgressPhoto? chosen = await Navigator.of(context).push(
      statsPageRoute<ProgressPhoto>(const ProgressGalleryPage(picking: true)),
    );
    if (chosen == null || !mounted) return;
    setState(() {
      if (slot == 0) {
        _firstId = chosen.id;
      } else {
        _lastId = chosen.id;
      }
      _message = null;
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final AppState state = AppScope.read(context);
      final List<GoalPhaseSpan> spans = _spans(state);
      final List<WeightEntry> weights = _weightsFor(state, spans);
      if (weights.isEmpty) {
        setState(() => _message = 'NO WEIGH-INS IN THIS PHASE YET');
        return;
      }
      final List<ProgressPhoto> photos = _photosFor(state, spans, _mode);
      // Photos load asynchronously; wait so the PNG never shows an empty box.
      final Uint8List? avatar = decodeProfilePhoto(state.settings.photo);
      final List<ImageProvider> images = <ImageProvider>[
        if (avatar != null) MemoryImage(avatar),
        for (final ProgressPhoto photo in photos) state.imageFor(photo),
      ];
      await Future.wait(
        images.map(
          (ImageProvider image) => precacheImage(image, context),
        ),
      );
      await WidgetsBinding.instance.endOfFrame;
      final RenderObject? object = _cardKey.currentContext?.findRenderObject();
      if (object is! RenderRepaintBoundary) {
        setState(() => _message = 'COULD NOT RENDER THE IMAGE');
        return;
      }
      final ui.Image image = await object.toImage(pixelRatio: 3);
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) {
        setState(() => _message = 'COULD NOT RENDER THE IMAGE');
        return;
      }
      final bool saved = await saveBytes(
        fileName: 'gymfi-progress-${dateKeyOf(DateTime.now())}.png',
        bytes: data.buffer.asUint8List(),
        mimeType: 'image/png',
        dialogTitle: 'Save GymFi progress',
      );
      if (!mounted) return;
      setState(
        () => _message =
            saved ? 'PNG SAVED — CHECK YOUR FILES OR DOWNLOADS' : 'EXPORT CANCELLED',
      );
    } catch (_) {
      if (mounted) setState(() => _message = 'COULD NOT SAVE THE PNG');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The caps line on the card: the phase and the dates its weigh-ins cover,
  /// or every weigh-in under `ALL TIME`.
  String _rangeTitle(
    List<GoalPhaseSpan> spans,
    GoalPhaseSpan? span,
    List<WeightEntry> weights,
  ) {
    if (span != null) return phaseRangeTitle(span);
    if (spans.length < 2 || weights.isEmpty) return '';
    final DateTime first = parseDateKey(weights.first.date);
    final DateTime last = parseDateKey(weights.last.date);
    if (isSameDay(first, last)) {
      return 'ALL TIME · ${shortDate(first).toUpperCase()}';
    }
    return 'ALL TIME · ${dateRangeLabel(first, last).toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;
    final List<GoalPhaseSpan> spans = _spans(state);
    final GoalPhaseSpan? span = _span(spans);
    final List<WeightEntry> weights = _weightsFor(state, spans);
    final List<ProgressPhoto> rangePhotos = _photosInRange(state, spans);
    final bool hasPhotos = rangePhotos.isNotEmpty;
    final bool canPick = rangePhotos.length > 1;
    final ProgressShareMode mode = hasPhotos ? _mode : ProgressShareMode.trend;
    final List<ProgressPhoto> shown = _photosFor(state, spans, mode);
    final String rangeTitle = _rangeTitle(spans, span, weights);
    final List<int> breaks = span == null
        ? <int>[
            for (final PhaseBreak mark in phaseBreaks(
              state.weightsOldestFirst,
              spans,
            ))
              mark.weightIndex,
          ]
        : const <int>[];

    return SheetFrame(
      title: 'Share progress',
      subtitle: 'A GymFi card of your weight trend',
      onClose: () => Navigator.of(context).pop(),
      footer: PrimaryButton(
        key: const ValueKey<String>('share-progress-save'),
        label: _busy ? 'Saving…' : 'Save PNG',
        onPressed: _busy || weights.isEmpty ? null : _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              _ModeTile(
                key: const ValueKey<String>('share-mode-trend'),
                label: 'Trend',
                selected: mode == ProgressShareMode.trend,
                onTap: () => _setMode(ProgressShareMode.trend),
              ),
              const SizedBox(width: 8),
              _ModeTile(
                key: const ValueKey<String>('share-mode-photos'),
                label: 'Trend + Photos',
                selected: mode == ProgressShareMode.photos,
                enabled: hasPhotos,
                onTap: () => _setMode(ProgressShareMode.photos),
              ),
            ],
          ),
          if (!hasPhotos) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'ADD A PROGRESS PHOTO TO SHARE ONE',
              textAlign: TextAlign.center,
              style: T.label(7.5, p.slateMuted, spacing: 1),
            ),
          ],
          if (spans.length > 1) ...<Widget>[
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (int i = spans.length - 1; i >= 0; i--) ...<Widget>[
                    if (i < spans.length - 1) const SizedBox(width: 6),
                    _RangeChip(
                      key: ValueKey<String>('share-range-${spans[i].index}'),
                      label: phaseChipLabel(spans[i]),
                      selected:
                          !_allTime &&
                          (_phaseId == null
                              ? i == spans.length - 1
                              : _phaseId == spans[i].phase.id),
                      onTap: () => _setRange(phaseId: spans[i].phase.id),
                    ),
                  ],
                  const SizedBox(width: 6),
                  _RangeChip(
                    key: const ValueKey<String>('share-range-all'),
                    label: 'All time',
                    selected: _allTime,
                    onTap: () => _setRange(allTime: true),
                  ),
                ],
              ),
            ),
          ],
          if (mode == ProgressShareMode.photos && canPick) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(Icons.photo_library_outlined, size: 12, color: p.slateMuted),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'TAP A PHOTO ON THE CARD TO SWAP IT',
                    style: T.label(7.5, p.slateMuted, spacing: 1),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: RepaintBoundary(
                key: _cardKey,
                child: ProgressShareCard(
                  weights: weights,
                  unit: state.settings.unit,
                  goal: span?.phase.goal ?? state.settings.goal,
                  settings: state.settings,
                  photos: shown,
                  rangeTitle: rangeTitle,
                  rangeIsPhase: span != null,
                  phaseBreaks: breaks,
                  // No badge while saving: the PNG must not show it.
                  onPickPhoto: _busy || !canPick ? null : _pick,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _message ??
                (weights.isEmpty
                    ? 'NO WEIGH-INS IN THIS PHASE YET.'
                    : 'THE IMAGE USES YOUR CURRENT UNITS AND COLOURS.'),
            textAlign: TextAlign.center,
            style: T.label(7.5, p.slateMuted, spacing: 1.1),
          ),
        ],
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Widget tile = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? p.primary : p.subCard,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: selected ? p.primary : p.hairline),
      ),
      child: Text(
        label.toUpperCase(),
        style: T.label(
          8.5,
          selected ? p.onPrimary : p.slateMuted,
          spacing: 1.1,
        ),
      ),
    );
    return Expanded(
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onTap : null,
          child: tile,
        ),
      ),
    );
  }
}

/// A chip that switches the share card between phases and all time.
class _RangeChip extends StatelessWidget {
  const _RangeChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        height: 34,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? p.primary : p.subCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? p.primary : p.hairline),
        ),
        child: Text(
          label.toUpperCase(),
          style: T.label(
            7.5,
            selected ? p.onPrimary : p.slateMuted,
            spacing: 0.8,
          ),
        ),
      ),
    );
  }
}
