// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.
// Contains parts adapted from GymMane 2.7.0 (Copyright (C) 2026 InlitX,
// GPL-3.0-only with its section 7(b) attribution term). See CREDITS.md.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/catalog_exercise.dart';
import '../models/session_draft.dart';
import '../models/workout.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/media.dart';
import '../util/muscles.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/demo_video.dart';
import '../widgets/exercise_art.dart';
import 'exercise_note_sheet.dart';
import 'exercise_picker_sheet.dart';

/// Opens one exercise. A "next time only" note shows for this visit, then it is
/// removed, unless the user changed it while the sheet was open.
Future<void> showExerciseDetail(
  BuildContext context, {
  required String dayId,
  required String exerciseId,
}) async {
  final AppState state = AppScope.of(context);
  final String seenNote = _oneOffNote(state, dayId, exerciseId);
  await showAppSheet<void>(
    context: context,
    builder: (BuildContext _) =>
        ExerciseDetailSheet(dayId: dayId, exerciseId: exerciseId),
  );
  if (seenNote.isEmpty) return;
  final String now = _oneOffNote(state, dayId, exerciseId);
  if (now == seenNote) state.setExerciseNote(dayId, exerciseId, '');
}

/// The note that is due only once, or an empty string.
String _oneOffNote(AppState state, String dayId, String exerciseId) {
  for (final WorkoutDay day in state.workoutSplit.days) {
    if (day.id != dayId) continue;
    for (final Exercise exercise in day.exercises) {
      if (exercise.id == exerciseId && !exercise.notePinned) return exercise.note;
    }
  }
  return '';
}

/// One exercise: its animation, what it trains, how to do it, and the sets the
/// user ticks off while training.
class ExerciseDetailSheet extends StatelessWidget {
  const ExerciseDetailSheet({
    super.key,
    required this.dayId,
    required this.exerciseId,
  });

  final String dayId;
  final String exerciseId;

  WorkoutDay? _day(AppState state) {
    for (final WorkoutDay day in state.workoutSplit.days) {
      if (day.id == dayId) return day;
    }
    return null;
  }

  Exercise? _exercise(WorkoutDay? day) {
    if (day == null) return null;
    for (final Exercise exercise in day.exercises) {
      if (exercise.id == exerciseId) return exercise;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;
    final WorkoutDay? day = _day(state);
    final Exercise? exercise = _exercise(day);
    if (day == null || exercise == null) {
      return SheetFrame(
        title: 'Exercise',
        onClose: () => Navigator.of(context).pop(),
        child: Text(
          'This exercise is no longer in the day.',
          style: T.body(13, p.slateMuted),
        ),
      );
    }

    final bool checked = state.isDraftChecked(day, exercise);
    final List<SetEntry> rows = state.setsFor(day, exercise);
    final int doneSets = rows.where((SetEntry entry) => entry.done).length;
    final bool allSetsDone = doneSets == rows.length;
    final List<String> muscles = <String>{
      ...exercise.muscles,
      ...musclesForExercise(exercise.name),
    }.toList(growable: false);

    return SheetFrame(
      title: exercise.name,
      subtitle: muscles.isEmpty
          ? exercise.equipment.toUpperCase()
          : muscles.map(muscleLabelOf).join(' · ').toUpperCase(),
      onClose: () => Navigator.of(context).pop(),
      bodyPadding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          PrimaryButton(
            key: const ValueKey<String>('exercise-done'),
            label: allSetsDone ? 'Done' : 'Set done',
            icon: allSetsDone
                ? Icons.check_circle_rounded
                : Icons.check_circle_outline_rounded,
            height: 54,
            fontSize: 10.5,
            onPressed: allSetsDone
                ? () {
                    if (!checked) state.toggleDraftCheck(day, exercise);
                    Navigator.of(context).pop();
                  }
                : () {
                    // GymMane style: one press finishes the next set, so three
                    // sets need three presses and then the button reads Done.
                    final int next =
                        rows.indexWhere((SetEntry entry) => !entry.done);
                    if (next < 0) return;
                    state.updateDraftSet(day, exercise, next, done: true);
                  },
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: GlassButton(
                  key: const ValueKey<String>('exercise-replace'),
                  label: 'Replace',
                  icon: Icons.swap_horiz_rounded,
                  height: 44,
                  onPressed: () async {
                    final CatalogExercise? picked =
                        await showExercisePicker(context, replacing: true);
                    if (picked == null || !context.mounted) return;
                    state.replaceExercise(day.id, exercise.id, picked);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GlassButton(
                  key: const ValueKey<String>('exercise-remove'),
                  label: 'Remove',
                  icon: Icons.delete_outline_rounded,
                  height: 44,
                  textColor: p.danger,
                  onPressed: () {
                    state.deleteExercise(day.id, exercise.id);
                    Navigator.of(context).pop();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ExerciseArt(
            slug: exercise.art,
            height: 200,
            radius: 24,
            live: true,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: <Widget>[
              PillTag(text: modeLabelOf(exercise.mode), icon: Icons.straighten_rounded),
              if (exercise.equipment.isNotEmpty)
                PillTag(
                  text: exercise.equipment,
                  icon: Icons.fitness_center_rounded,
                  color: p.slateSecondary,
                ),
              PillTag(
                text: '${exercise.sets} sets',
                icon: Icons.repeat_rounded,
                color: p.slateSecondary,
              ),
            ],
          ),
          if (exercise.note.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            _ExerciseNote(note: exercise.note, pinned: exercise.notePinned),
          ],
          if (exercise.demo.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            _DemoCard(demo: exercise.demo),
          ],
          const SizedBox(height: 20),
          Row(
            children: <Widget>[
              SectionLabel('Sets', icon: Icons.list_alt_rounded, fontSize: 9, spacing: 1.6),
              const Spacer(),
              TextButton.icon(
                key: const ValueKey<String>('add-set'),
                onPressed: () {
                  if (!state.addDraftSet(day, exercise)) {
                    showToast(
                      context,
                      '30 sets is the limit for one exercise',
                    );
                  }
                },
                icon: Icon(Icons.add_rounded, size: 16, color: p.primary),
                label: Text('ADD SET', style: T.label(8.5, p.primary, spacing: 1.1)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (int i = 0; i < rows.length; i++)
            _SetRow(
              key: ValueKey<String>('set-row-$i'),
              index: i,
              entry: rows[i],
              mode: exercise.mode,
              unit: exercise.unit,
              canRemove: rows.length > 1,
              onWeight: (double value) =>
                  state.updateDraftSet(day, exercise, i, weight: value),
              onReps: (int value) =>
                  state.updateDraftSet(day, exercise, i, reps: value),
              onDone: () =>
                  state.updateDraftSet(day, exercise, i, done: !rows[i].done),
              onRemove: () => state.removeDraftSet(day, exercise, i),
            ),
          const SizedBox(height: 6),
          Text(
            allSetsDone
                ? 'ALL ${rows.length} SETS DONE · TAP DONE TO FINISH'
                : 'SET ${doneSets + 1} OF ${rows.length} · TAP SET DONE WHEN YOU FINISH IT',
            textAlign: TextAlign.center,
            style: T.label(7.5, p.slateMuted, spacing: 1.1),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: _HowToPanel(steps: exercise.steps)),
              const SizedBox(width: 8),
              _NoteButton(
                hasNote: exercise.note.isNotEmpty,
                onTap: () async {
                  final ExerciseNoteResult? result = await showExerciseNoteSheet(
                    context,
                    initial: exercise.note,
                    initialPinned: exercise.notePinned,
                  );
                  if (result == null || !context.mounted) return;
                  state.setExerciseNote(
                    day.id,
                    exercise.id,
                    result.removed ? '' : result.text,
                    pinned: result.pinned,
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The tip pinned to one exercise, above the sets.
class _ExerciseNote extends StatelessWidget {
  const _ExerciseNote({required this.note, required this.pinned});

  final String note;
  final bool pinned;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: p.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.primary.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            pinned ? Icons.push_pin_rounded : Icons.sticky_note_2_outlined,
            size: 16,
            color: p.primary,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(note, style: T.body(12.5, p.foreground, height: 1.45)),
          ),
        ],
      ),
    );
  }
}

/// The pencil-on-paper button that opens the note editor.
class _NoteButton extends StatelessWidget {
  const _NoteButton({required this.hasNote, required this.onTap});

  final bool hasNote;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Semantics(
      button: true,
      label: hasNote ? 'Edit exercise note' : 'Add exercise note',
      child: GestureDetector(
        key: const ValueKey<String>('exercise-note'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 46,
          height: 44,
          decoration: BoxDecoration(
            color: hasNote ? p.primary.withValues(alpha: 0.12) : p.subCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: hasNote ? p.primary.withValues(alpha: 0.35) : p.hairline,
            ),
          ),
          child: Icon(Icons.edit_note_rounded, size: 22, color: p.primary),
        ),
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  const _SetRow({
    super.key,
    required this.index,
    required this.entry,
    required this.mode,
    required this.unit,
    required this.canRemove,
    required this.onWeight,
    required this.onReps,
    required this.onDone,
    required this.onRemove,
  });

  final int index;
  final SetEntry entry;
  final String mode;
  final String unit;
  final bool canRemove;
  final ValueChanged<double> onWeight;
  final ValueChanged<int> onReps;
  final VoidCallback onDone;
  final VoidCallback onRemove;

  String get _targetLabel => switch (mode) {
        'time' => 'SEC',
        'distance' => 'KM',
        _ => 'REPS',
      };

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final bool single = mode != 'reps';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      decoration: BoxDecoration(
        color: entry.done ? p.primary.withValues(alpha: 0.08) : p.subCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: entry.done ? p.primary.withValues(alpha: 0.4) : p.hairline,
        ),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 22,
            child: Text(
              '${index + 1}',
              textAlign: TextAlign.center,
              style: T.label(10, entry.done ? p.primary : p.slateMuted, spacing: 0),
            ),
          ),
          const SizedBox(width: 6),
          if (single)
            Expanded(
              child: _NumberField(
                key: ValueKey<String>('set-value-$index'),
                value: mode == 'distance'
                    ? _trim(entry.weight)
                    : entry.reps.toString(),
                suffix: _targetLabel,
                onChanged: (String raw) {
                  final double? value = double.tryParse(raw);
                  if (value == null) return;
                  if (mode == 'distance') {
                    onWeight(value);
                  } else {
                    onReps(value.round());
                  }
                },
              ),
            )
          else ...<Widget>[
            Expanded(
              child: _NumberField(
                key: ValueKey<String>('set-weight-$index'),
                value: _trim(entry.weight),
                suffix: unit.toUpperCase(),
                onChanged: (String raw) => onWeight(double.tryParse(raw) ?? 0),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _NumberField(
                key: ValueKey<String>('set-reps-$index'),
                value: entry.reps.toString(),
                suffix: _targetLabel,
                onChanged: (String raw) => onReps(double.tryParse(raw)?.round() ?? 0),
              ),
            ),
          ],
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: entry.done
                ? 'Set ${index + 1} done, tap to undo'
                : 'Mark set ${index + 1} done',
            child: GestureDetector(
              key: ValueKey<String>('set-done-$index'),
              behavior: HitTestBehavior.opaque,
              onTap: onDone,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: entry.done ? p.primary : Colors.transparent,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: entry.done ? p.primary : p.border,
                    width: 1.4,
                  ),
                ),
                // An empty ring is the whole control; only a done set shows a
                // mark inside it.
                child: entry.done
                    ? Center(
                        child: Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: p.onPrimary,
                        ),
                      )
                    : null,
              ),
            ),
          ),
          if (canRemove)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: RoundIconButton(
                icon: Icons.close_rounded,
                onTap: onRemove,
                size: 28,
                iconSize: 13,
                radius: 9,
                background: Colors.transparent,
                color: p.slateMuted,
                border: false,
              ),
            ),
        ],
      ),
    );
  }

  static String _trim(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toString();
}

/// How to perform the movement, folded away so the sets come first.
class _HowToPanel extends StatefulWidget {
  const _HowToPanel({required this.steps});

  final List<String> steps;

  @override
  State<_HowToPanel> createState() => _HowToPanelState();
}

class _HowToPanelState extends State<_HowToPanel> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final bool hasSteps = widget.steps.isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: p.isDark ? p.subCard : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            key: const ValueKey<String>('how-to-toggle'),
            onTap: hasSteps ? () => setState(() => _open = !_open) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: <Widget>[
                  Icon(Icons.menu_book_rounded, size: 16, color: p.primary),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'HOW TO',
                      style: T.label(9, p.foreground, spacing: 1.5),
                    ),
                  ),
                  Text(
                    hasSteps ? '${widget.steps.length} STEPS' : 'NO STEPS',
                    style: T.label(7.5, p.slateMuted, spacing: 0.9),
                  ),
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 180),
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
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            sizeCurve: Curves.easeOutCubic,
            crossFadeState:
                _open ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity, height: 0),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (!hasSteps)
                    Text(
                      'NO INSTRUCTIONS FOR THIS EXERCISE.',
                      style: T.label(8, p.slateMuted, spacing: 1.2),
                    )
                  else
                    for (int i = 0; i < widget.steps.length; i++) ...<Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            width: 19,
                            height: 19,
                            margin: const EdgeInsets.only(top: 1),
                            decoration: BoxDecoration(
                              color: p.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Center(
                              child: Text(
                                '${i + 1}',
                                style: T.label(8.5, p.primary, spacing: 0),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              widget.steps[i],
                              style: T.body(12.5, p.slateSecondary, height: 1.45),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The demo the user attached to a custom exercise: an image, a GIF, a clip
/// from the device, or a video link.
class _DemoCard extends StatelessWidget {
  const _DemoCard({required this.demo});

  final String demo;

  bool get _looksLikeImage {
    final String lower = demo.toLowerCase();
    if (lower.startsWith('data:image')) return true;
    if (lower.startsWith('http')) {
      return <String>['.png', '.jpg', '.jpeg', '.gif', '.webp']
          .any(lower.contains);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    if (isVideoDemo(demo)) {
      return DemoVideo(src: demo, height: 200, radius: 18);
    }
    if (!_looksLikeImage) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: p.subCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.hairline),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.play_circle_outline_rounded, size: 20, color: p.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('DEMO VIDEO', style: T.label(7.5, p.primary, spacing: 1.2)),
                  const SizedBox(height: 3),
                  Text(demo, style: T.body(11.5, p.slateSecondary)),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final Widget image = demo.startsWith('http')
        ? Image.network(demo, height: 170, fit: BoxFit.cover)
        : Image(
            image: AppScope.of(context).photos.image(demo),
            height: 170,
            fit: BoxFit.cover,
            errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
                Container(
              height: 120,
              alignment: Alignment.center,
              color: p.subCard,
              child: Text('DEMO IMAGE MISSING', style: T.label(8, p.slateMuted, spacing: 1.2)),
            ),
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(width: double.infinity, child: image),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    super.key,
    required this.value,
    required this.suffix,
    required this.onChanged,
  });

  final String value;
  final String suffix;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return TextFormField(
      initialValue: value,
      onChanged: onChanged,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textAlign: TextAlign.center,
      style: T.number(15, p.foreground),
      cursorColor: p.primary,
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: p.isDark ? p.field : Colors.white,
        suffixText: suffix,
        suffixStyle: T.label(7.5, p.slateMuted, spacing: 0.8),
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.primary.withValues(alpha: 0.5)),
        ),
      ),
    );
  }
}
