// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.
// Contains parts adapted from GymMane 2.7.0 (Copyright (C) 2026 InlitX,
// GPL-3.0-only with its section 7(b) attribution term). See CREDITS.md.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/catalog_exercise.dart';
import '../models/routine.dart';
import '../models/session_draft.dart';
import '../models/workout.dart';
import '../sheets/exercise_detail_sheet.dart';
import '../sheets/exercise_picker_sheet.dart';
import '../sheets/session_detail_sheet.dart';
import '../sheets/session_recap_sheet.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/day_icon.dart';
import '../util/muscles.dart';
import '../util/split_plans.dart';
import '../util/training_stats.dart';
import '../widgets/app_sheet.dart';
import '../widgets/body_map.dart';
import '../widgets/common.dart';
import '../widgets/confirm_sheet.dart';
import '../widgets/exercise_art.dart';
import '../widgets/glyph_icon.dart';

class _SplitTemplate {
  const _SplitTemplate(this.name, this.pattern);

  final String name;
  final List<String> pattern;
}

/// Base rotations. Rest days are absent on purpose: the weekly goal counts
/// training sessions, so a N-session goal builds N day chips.
const List<_SplitTemplate> _splitTemplates = <_SplitTemplate>[
  _SplitTemplate('Push / Pull / Legs', <String>['Push Day', 'Pull Day', 'Leg Day']),
  _SplitTemplate('Upper / Lower', <String>['Upper Body', 'Lower Body']),
  _SplitTemplate('Full Body', <String>['Full Body Session']),
  _SplitTemplate('Bodybuilding split', <String>[
    'Chest & Triceps',
    'Back & Biceps',
    'Legs',
    'Shoulders',
  ]),
];

/// Train: the week routine, the selected day with its body map, the exercise
/// list with checkpoints, and the picker that fills it from GymMane's library.
class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  String? _selectedDayId;
  bool _editing = false;
  DateTime _sessionDate = DateTime.now();

  /// Days whose pinned note the user closed for this visit. Pinned notes are
  /// not deleted, so they come back on the next visit.
  final Set<String> _hiddenNotes = <String>{};

  WorkoutDay? _activeDay(AppState state, List<WorkoutDay> days) {
    if (days.isEmpty) return null;
    for (final WorkoutDay day in days) {
      if (day.id == _selectedDayId) return day;
    }
    // First visit: open the day the routine puts on today.
    final String? slot = state.routine.slotAt(DateTime.now().weekday - 1);
    for (final WorkoutDay day in days) {
      if (day.id == slot) return day;
    }
    return days.first;
  }

  void _setupSplit(AppState state, List<String> titles) {
    final WorkoutSplit split = state.workoutSplit.copyWith(
      days: <WorkoutDay>[
        for (int i = 0; i < titles.length; i++)
          WorkoutDay(
            id: state.uuid.v4(),
            title: titles[i],
            // The default gym glyphs rotate, so a new week is not all dumbbells.
            icon: glyphKeyForIndex(i),
            exercises: const <Exercise>[],
          ),
      ],
      isConfigured: true,
    );
    state.setSplit(split);
    state.setRoutine(
      Routine.fromDayIds(<String>[for (final WorkoutDay day in split.days) day.id]),
    );
    setState(() {
      _selectedDayId = split.days.first.id;
      _editing = false;
    });
  }

  Future<void> _addDay(AppState state) async {
    final AppColors p = context.palette;
    final TextEditingController controller =
        TextEditingController(text: 'Day ${state.workoutSplit.days.length + 1}');
    final String? title = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: p.sheet,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Text('ADD A DAY', style: T.title(17, p.foreground)),
        content: AppField(
          controller: controller,
          hint: 'e.g. Upper Body',
          autofocus: true,
          textCapitalization: TextCapitalization.words,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text('CANCEL', style: T.label(9, p.slateMuted, spacing: 1.2)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: Text('ADD', style: T.label(9, p.primary, spacing: 1.2)),
          ),
        ],
      ),
    );
    controller.dispose();
    final String name = title?.trim() ?? '';
    if (name.isEmpty) return;
    final String id = state.addDay(name);
    final int free = state.routine.slots.indexWhere(
      (String? slot) => slot == null || slot == Routine.rest,
    );
    if (free >= 0) state.assignWeekday(free, id);
    setState(() {
      _selectedDayId = id;
      _editing = true;
    });
  }

  Future<void> _addExercise(AppState state, WorkoutDay day) async {
    final CatalogExercise? picked = await showExercisePicker(context);
    if (picked == null || !mounted) return;
    state.addLibraryExercise(day.id, picked);
  }

  Future<void> _replaceExercise(AppState state, WorkoutDay day, Exercise exercise) async {
    final CatalogExercise? picked =
        await showExercisePicker(context, replacing: true);
    if (picked == null || !mounted) return;
    state.replaceExercise(day.id, exercise.id, picked);
  }

  Future<void> _openMenu(AppState state, WorkoutDay day, Exercise exercise) async {
    final _ExerciseAction? action = await showAppSheet<_ExerciseAction>(
      context: context,
      builder: (BuildContext _) => _ExerciseMenuSheet(exercise: exercise),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _ExerciseAction.replace:
        await _replaceExercise(state, day, exercise);
      case _ExerciseAction.moveUp:
        state.moveExercise(day.id, exercise.id, -1);
      case _ExerciseAction.moveDown:
        state.moveExercise(day.id, exercise.id, 1);
      case _ExerciseAction.remove:
        state.deleteExercise(day.id, exercise.id);
        showToast(context, '${exercise.name} removed');
    }
  }

  void _dismissNote(AppState state, WorkoutDay day) {
    if (day.notePinned) {
      setState(() => _hiddenNotes.add(day.id));
      showToast(context, 'Pinned note comes back next time');
      return;
    }
    state.clearDayNote(day.id);
    showToast(context, 'Note removed');
  }

  Future<void> _pickSessionDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _sessionDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked != null && mounted) setState(() => _sessionDate = picked);
  }

  Future<void> _logDay(AppState state, WorkoutDay day, int doneCount, int sets) async {
    final bool ok = await showConfirmSheet(
      context,
      title: 'Log ${day.title}?',
      message:
          '$doneCount of ${day.exercises.length} exercises are marked done and $sets sets are ticked. This saves the session on ${shortDate(_sessionDate)} and counts the day as trained.',
      confirmLabel: 'Log day',
      icon: Icons.local_fire_department_rounded,
    );
    if (!ok || !mounted) return;
    final WorkoutLog? log = state.completeWorkout(day, date: _sessionDate);
    if (log == null || !mounted) {
      showToast(context, 'That day is already logged');
      return;
    }
    await showSessionRecap(context, log);
    if (mounted) setState(() => _sessionDate = DateTime.now());
  }

  Future<void> _undoLog(AppState state, String logId) async {
    final bool ok = await showConfirmSheet(
      context,
      title: 'Undo this log?',
      message:
          'The session comes off your history. Your sets stay on screen, so you can add what you missed and log again.',
      confirmLabel: 'Undo log',
      icon: Icons.undo_rounded,
      danger: true,
    );
    if (!ok || !mounted) return;
    state.deleteWorkoutLog(logId);
    showToast(context, 'Log removed, keep training');
  }

  void _openWeekday(AppState state, int weekday) {
    final DateTime weekStart = startOfWeek(DateTime.now());
    final DateTime date = weekStart.add(Duration(days: weekday));
    showAppSheet<void>(
      context: context,
      builder: (BuildContext _) => _WeekdaySheet(
        date: date,
        onOpenDay: (String dayId) => setState(() {
          _selectedDayId = dayId;
          _editing = false;
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;

    if (!state.workoutSplit.isConfigured) {
      return _SplitSetup(
        weeklyGoal: state.settings.weeklyGoal,
        onCreate: (List<String> titles) => _setupSplit(state, titles),
      );
    }

    final List<WorkoutDay> days = state.workoutSplit.days;
    final WorkoutDay? day = _activeDay(state, days);
    if (day == null) {
      return const Center(child: Text('No training days'));
    }

    final DateTime today = DateTime.now();
    final DateTime weekStart = startOfWeek(today);
    final String sessionKey = dateKeyOf(_sessionDate);
    final WorkoutLog? sessionLog =
        state.workoutLogForDateKeyAndDay(sessionKey, day.id);
    final bool loggedThisDay = sessionLog != null;
    final bool isTodaysDay = state.routine.slotAt(today.weekday - 1) == day.id;
    final List<String> muscles = _musclesOf(day);
    final int checked = day.exercises
        .where((Exercise exercise) => state.isDraftChecked(day, exercise))
        .length;
    final int plannedSets =
        day.exercises.fold<int>(0, (int sum, Exercise e) => sum + e.sets);
    final int tickedSets = day.exercises.fold<int>(
      0,
      (int sum, Exercise e) =>
          sum + state.setsFor(day, e).where((SetEntry entry) => entry.done).length,
    );
    final int weekSessions = <int>{
      for (int i = 0; i < 7; i++)
        if (state.hasSessionOn(dateKeyOf(weekStart.add(Duration(days: i))))) i,
    }.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 28),
      child: CenteredBody(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Header(date: today, sessions: weekSessions, goal: state.settings.weeklyGoal),
            const SizedBox(height: 14),
            GymCard(
              radius: 22,
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
              child: _WeekRow(
                state: state,
                today: today,
                selectedDayId: day.id,
                onTap: (int weekday) => _openWeekday(state, weekday),
                onSwap: (int from, int to) => state.swapWeekdays(from, to),
              ),
            ),
            const SizedBox(height: 16),
            GymCard(
              radius: 26,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 44,
                        height: 44,
                        margin: const EdgeInsets.only(right: 11, top: 2),
                        decoration: BoxDecoration(
                          color: p.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: GlyphIcon(
                          glyph: dayGlyphOf(day),
                          size: 20,
                          color: p.primary,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              isTodaysDay
                                  ? 'TODAY · DAY ${days.indexOf(day) + 1} OF ${days.length}'
                                  : 'DAY ${days.indexOf(day) + 1} OF ${days.length}',
                              style: T.label(
                                7.5,
                                isTodaysDay ? p.primary : p.slateMuted,
                                spacing: 1.6,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              day.title.toUpperCase(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: T.display(23, p.foreground, spacing: -0.7),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${day.exercises.length} EXERCISE${day.exercises.length == 1 ? '' : 'S'} · $plannedSets SETS',
                              style: T.label(8, p.slateSecondary, spacing: 1.1),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      RoundIconButton(
                        key: const ValueKey<String>('train-edit-day'),
                        icon: _editing ? Icons.check_rounded : Icons.tune_rounded,
                        onTap: () => setState(() => _editing = !_editing),
                        size: 38,
                        iconSize: 17,
                        radius: 12,
                        background: _editing ? p.primary : p.subCard,
                        color: _editing ? p.onPrimary : p.slateSecondary,
                        border: false,
                      ),
                    ],
                  ),
                  if (day.note.isNotEmpty && !_hiddenNotes.contains(day.id)) ...<Widget>[
                    const SizedBox(height: 12),
                    _DayNote(
                      note: day.note,
                      pinned: day.notePinned,
                      onDismiss: () => _dismissNote(state, day),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      SizedBox(
                        width: 112,
                        child: BodyHeatMap(
                          sex: state.settings.sex,
                          tone: state.settings.heatTone,
                          intensity: <String, double>{
                            for (final String id in muscles) id: 1,
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'TRAINING TODAY',
                              style: T.label(7.5, p.slateMuted, spacing: 1.4),
                            ),
                            const SizedBox(height: 8),
                            if (muscles.isEmpty)
                              Text(
                                'NO MUSCLES PICKED YET',
                                style: T.label(8, p.slateMuted, spacing: 1.1),
                              )
                            else
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: <Widget>[
                                  for (final String id in muscles)
                                    _MuscleChip(id: id, active: true),
                                ],
                              ),
                            const SizedBox(height: 10),
                            Text(
                              _editing
                                  ? 'TAP A MUSCLE TO ADD OR REMOVE IT'
                                  : 'TAP THE TUNE ICON TO CHANGE MUSCLES',
                              style: T.label(7, p.slateMuted, spacing: 1),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_editing) ...<Widget>[
                    const SizedBox(height: 16),
                    Container(height: 1, color: p.hairline),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: ValueKey<String>('day-title-${day.id}'),
                      initialValue: day.title,
                      onChanged: (String value) => state.renameDay(day.id, value),
                      style: T.title(16, p.foreground),
                      cursorColor: p.primary,
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: p.isDark ? p.field : Colors.white,
                        labelText: 'DAY NAME',
                        labelStyle: T.label(8, p.slateMuted, spacing: 1.2),
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: p.hairline),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: p.primary.withValues(alpha: 0.5)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: ValueKey<String>('day-note-${day.id}'),
                      initialValue: day.note,
                      maxLines: 3,
                      onChanged: (String value) =>
                          state.setDayNote(day.id, value, pinned: day.notePinned),
                      style: T.body(13, p.foreground, height: 1.4),
                      cursorColor: p.primary,
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: p.isDark ? p.field : Colors.white,
                        hintText: 'e.g. Hands closer on the bench next time',
                        hintStyle: T.body(12.5, p.slateMuted),
                        labelText: 'COMMENT FOR THIS DAY',
                        labelStyle: T.label(8, p.slateMuted, spacing: 1.2),
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: p.hairline),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: p.primary.withValues(alpha: 0.5)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        ChipButton(
                          key: const ValueKey<String>('day-note-pin'),
                          label: day.notePinned ? 'Pinned, every time' : 'Next time only',
                          active: day.notePinned,
                          padding:
                              const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                          onTap: () => state.setDayNote(
                            day.id,
                            day.note,
                            pinned: !day.notePinned,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            day.notePinned
                                ? 'STAYS UNTIL YOU CHANGE IT'
                                : 'GOES AWAY WHEN YOU CLOSE IT',
                            style: T.label(7, p.slateMuted, spacing: 0.8),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'MUSCLES FOR THIS DAY',
                      style: T.label(8, p.slateMuted, spacing: 1.4),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        for (final Muscle muscle in kMuscles)
                          _MuscleChip(
                            id: muscle.id,
                            active: muscles.contains(muscle.id),
                            onTap: () {
                              final List<String> next = muscles.toList();
                              if (!next.remove(muscle.id)) next.add(muscle.id);
                              state.setDayMuscles(day.id, next);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: GlassButton(
                            key: const ValueKey<String>('train-add-day'),
                            label: 'Add day',
                            icon: Icons.add_rounded,
                            height: 42,
                            onPressed: () => _addDay(state),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: GlassButton(
                            label: 'Delete day',
                            icon: Icons.delete_outline_rounded,
                            height: 42,
                            textColor: p.danger,
                            onPressed: () async {
                              if (days.length <= 1) {
                                showToast(context, 'Keep at least one day');
                                return;
                              }
                              final bool remove = await showConfirmSheet(
                                context,
                                title: 'Delete ${day.title}?',
                                message:
                                    'The day and its exercises are removed, and its weekday slot becomes empty.',
                                confirmLabel: 'Delete day',
                                icon: Icons.delete_outline_rounded,
                                danger: true,
                              );
                              if (!remove || !context.mounted) return;
                              if (state.deleteDay(day.id)) {
                                setState(() {
                                  _selectedDayId = state.workoutSplit.days.first.id;
                                  _editing = false;
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                SectionLabel('Exercises', icon: Icons.fitness_center_rounded, fontSize: 9),
                const Spacer(),
                if (day.exercises.isNotEmpty)
                  Text(
                    '$checked / ${day.exercises.length} DONE',
                    style: T.label(8, checked > 0 ? p.primary : p.slateMuted, spacing: 1),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (day.exercises.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 34),
                decoration: BoxDecoration(
                  color: p.subCard,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: p.hairline),
                ),
                child: Column(
                  children: <Widget>[
                    Icon(Icons.playlist_add_rounded,
                        size: 32, color: p.foreground.withValues(alpha: 0.1)),
                    const SizedBox(height: 10),
                    Text(
                      'NO EXERCISES IN THIS DAY YET',
                      style: T.label(8, p.slateMuted, spacing: 1.3),
                    ),
                  ],
                ),
              )
            else
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final double rowWidth = constraints.maxWidth;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (int i = 0; i < day.exercises.length; i++) ...<Widget>[
                        _DraggableExerciseRow(
                          key: ValueKey<String>('exercise-row-${day.exercises[i].id}'),
                          width: rowWidth,
                          exercise: day.exercises[i],
                          checked: state.isDraftChecked(day, day.exercises[i]),
                          onTap: () => showExerciseDetail(
                            context,
                            dayId: day.id,
                            exerciseId: day.exercises[i].id,
                          ),
                          onCheck: () => toggleExerciseDone(
                            context,
                            state,
                            day,
                            day.exercises[i],
                          ),
                          onMenu: () => _openMenu(state, day, day.exercises[i]),
                          onDrop: (String id) =>
                              state.moveExerciseTo(day.id, id, i),
                        ),
                        const SizedBox(height: 8),
                      ],
                      _ExerciseListEnd(
                        onDrop: (String id) => state.moveExerciseTo(
                          day.id,
                          id,
                          day.exercises.length - 1,
                        ),
                      ),
                    ],
                  );
                },
              ),
            const SizedBox(height: 8),
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey<String>('train-add-exercise'),
                borderRadius: BorderRadius.circular(22),
                onTap: () => _addExercise(state, day),
                child: Ink(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: p.primary.withValues(alpha: 0.3), width: 1.6),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(Icons.add_rounded, size: 18, color: p.primary),
                      const SizedBox(width: 8),
                      Text('ADD EXERCISE', style: T.label(9.5, p.primary, spacing: 1.5)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (loggedThisDay) ...<Widget>[
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => showAppSheet<void>(
                    context: context,
                    builder: (BuildContext _) => SessionDetailSheet(log: sessionLog),
                  ),
                  child: Ink(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: p.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: p.primary.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.check_circle_rounded, size: 20, color: p.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'SESSION LOGGED · ${shortDate(_sessionDate).toUpperCase()}',
                                style: T.label(8, p.primary, spacing: 1.3),
                              ),
                              const SizedBox(height: 3),
                              Text(day.title.toUpperCase(), style: T.title(13, p.foreground)),
                            ],
                          ),
                        ),
                        Text(
                          '${sessionSets(sessionLog)} SET${sessionSets(sessionLog) == 1 ? '' : 'S'}',
                          style: T.label(8, p.slateMuted, spacing: 0.6),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.chevron_right_rounded, color: p.primary),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            Row(
              children: <Widget>[
                Text(
                  'LOG DATE',
                  style: T.label(8, p.slateMuted, spacing: 1.4),
                ),
                const Spacer(),
                TextButton.icon(
                  key: const ValueKey<String>('train-session-date'),
                  onPressed: _pickSessionDate,
                  icon: Icon(
                    Icons.calendar_today_rounded,
                    size: 14,
                    color: p.primary,
                  ),
                  label: Text(
                    shortDate(_sessionDate).toUpperCase(),
                    style: T.label(8.5, p.primary, spacing: 1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            PrimaryButton(
              key: const ValueKey<String>('train-log-day'),
              label: loggedThisDay ? 'Day logged' : 'Log day',
              icon: loggedThisDay
                  ? Icons.check_rounded
                  : Icons.local_fire_department_rounded,
              height: 58,
              fontSize: 11,
              onPressed: (loggedThisDay ||
                      day.exercises.isEmpty ||
                      (checked == 0 && tickedSets == 0))
                  ? null
                  : () => _logDay(state, day, checked, tickedSets),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    loggedThisDay
                        ? 'LOGGED · UNDO BELOW TO ADD WHAT YOU MISSED'
                        : checked == 0 && tickedSets == 0
                            ? 'TICK A SET OR MARK AN EXERCISE DONE'
                            : '$checked OF ${day.exercises.length} DONE · $tickedSets SETS TICKED',
                    textAlign: TextAlign.center,
                    style: T.label(7.5, p.slateMuted, spacing: 0.9),
                  ),
                ),
                if (!loggedThisDay && (checked > 0 || state.draftFor(day).hasWork))
                  TextButton(
                    onPressed: state.resetDraft,
                    child: Text(
                      'RESET',
                      style: T.label(8, p.slateMuted, spacing: 1.1),
                    ),
                  ),
                if (loggedThisDay)
                  TextButton(
                    key: const ValueKey<String>('train-undo-log'),
                    onPressed: () => _undoLog(state, sessionLog.id),
                    child: Text(
                      'UNDO LOG',
                      style: T.label(8, p.danger, spacing: 1.1),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// The day's own muscles, or the ones its exercises hit when it has none.
  List<String> _musclesOf(WorkoutDay day) {
    if (day.muscles.isNotEmpty) return day.muscles;
    final Set<String> found = <String>{};
    for (final Exercise exercise in day.exercises) {
      if (exercise.muscles.isNotEmpty) {
        found.addAll(exercise.muscles);
      } else {
        found.addAll(musclesForExercise(exercise.name));
      }
    }
    return found.toList(growable: false);
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.date, required this.sessions, required this.goal});

  final DateTime date;
  final int sessions;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('TRAINING', style: T.label(8.5, p.slateMuted, spacing: 2)),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  weekdayFullDate(date),
                  maxLines: 1,
                  style: T.display(21, p.foreground, spacing: -0.6),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(11, 7, 12, 7),
          decoration: BoxDecoration(
            color: p.subCard,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: p.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.event_available_rounded, size: 15, color: p.primary),
              const SizedBox(width: 6),
              Text(
                '$sessions/$goal',
                style: T.number(12.5, p.foreground),
              ),
              const SizedBox(width: 5),
              Text('THIS WEEK', style: T.label(6.5, p.slateMuted, spacing: 0.6)),
            ],
          ),
        ),
      ],
    );
  }
}

class _WeekRow extends StatefulWidget {
  const _WeekRow({
    required this.state,
    required this.today,
    required this.selectedDayId,
    required this.onTap,
    required this.onSwap,
  });

  final AppState state;
  final DateTime today;
  final String selectedDayId;
  final ValueChanged<int> onTap;
  final void Function(int from, int to) onSwap;

  @override
  State<_WeekRow> createState() => _WeekRowState();
}

class _WeekRowState extends State<_WeekRow> {
  /// The weekday under the drag, highlighted as the drop target.
  int? _hover;

  Widget _cell(int weekday, DateTime weekStart) => _WeekdayCell(
        key: ValueKey<String>('train-week-$weekday'),
        state: widget.state,
        date: weekStart.add(Duration(days: weekday)),
        today: widget.today,
        weekdayIndex: weekday,
        selectedDayId: widget.selectedDayId,
        onTap: () => widget.onTap(weekday),
      );

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final DateTime weekStart = startOfWeek(widget.today);
    return Row(
      children: <Widget>[
        for (int i = 0; i < 7; i++)
          Expanded(
            child: DragTarget<int>(
              onWillAcceptWithDetails: (DragTargetDetails<int> details) =>
                  details.data != i,
              onMove: (DragTargetDetails<int> details) {
                if (_hover != i) setState(() => _hover = i);
              },
              onLeave: (_) {
                if (_hover == i) setState(() => _hover = null);
              },
              onAcceptWithDetails: (DragTargetDetails<int> details) {
                widget.onSwap(details.data, i);
                setState(() => _hover = null);
              },
              builder: (
                BuildContext context,
                List<int?> candidate,
                List<dynamic> rejected,
              ) {
                final Widget cell = _cell(i, weekStart);
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: _hover == i
                        ? p.primary.withValues(alpha: 0.08)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _hover == i
                          ? p.primary.withValues(alpha: 0.4)
                          : Colors.transparent,
                    ),
                  ),
                  child: LongPressDraggable<int>(
                    data: i,
                    delay: const Duration(milliseconds: 220),
                    hapticFeedbackOnStart: true,
                    feedback: Material(
                      color: p.sheet,
                      elevation: 8,
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        width: 56,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(begin: 0, end: 1),
                            duration: const Duration(milliseconds: 170),
                            curve: Curves.easeOutBack,
                            builder: (
                              BuildContext context,
                              double value,
                              Widget? child,
                            ) =>
                                Transform.scale(scale: 1 + value * 0.18, child: child),
                            child: _cell(i, weekStart),
                          ),
                        ),
                      ),
                    ),
                    childWhenDragging: Opacity(opacity: 0.3, child: cell),
                    child: cell,
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _WeekdayCell extends StatelessWidget {
  const _WeekdayCell({
    super.key,
    required this.state,
    required this.date,
    required this.today,
    required this.weekdayIndex,
    required this.selectedDayId,
    required this.onTap,
  });

  final AppState state;
  final DateTime date;
  final DateTime today;
  final int weekdayIndex;
  final String selectedDayId;
  final VoidCallback onTap;

  WorkoutDay? get _planned {
    final String? slot = state.routine.slotAt(weekdayIndex);
    if (slot == null || slot == Routine.rest) return null;
    for (final WorkoutDay day in state.workoutSplit.days) {
      if (day.id == slot) return day;
    }
    return null;
  }

  String get _name {
    final String? slot = state.routine.slotAt(weekdayIndex);
    if (slot == Routine.rest) return 'REST';
    final WorkoutDay? planned = _planned;
    if (planned == null) return '—';
    return planned.title.trim();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final String key = dateKeyOf(date);
    final bool logged = state.hasSessionOn(key);
    final String? mark = state.dayMarkFor(key);
    final bool trained = logged || mark == 'trained';
    final bool skipped = mark == 'skip';
    final bool rest = state.routine.isRestAt(weekdayIndex);
    final bool isToday = isSameDay(date, today);
    final bool selected = _planned?.id == selectedDayId;

    final Color idleFill = p.isDark ? const Color(0xFF232323) : const Color(0xFFF1F5F9);
    final Color idleBorder = p.isDark ? const Color(0x3DFFFFFF) : const Color(0xFFCBD5E1);
    final Color fill = trained
        ? p.primary
        : skipped
            ? (p.isDark ? const Color(0xFF2A2A2A) : p.slateSecondary.withValues(alpha: 0.1))
            : idleFill;
    final Color border = trained || selected
        ? p.primary
        : isToday
            ? p.primary
            : idleBorder;

    return Semantics(
      button: true,
      label:
          '${weekdayName(date)}, ${rest ? 'rest day' : _name}${trained ? ', trained' : skipped ? ', skipped' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              weekdayShort(date).substring(0, 1).toUpperCase(),
              style: T.label(8.5, isToday ? p.primary : p.slateMuted, spacing: 0.4),
            ),
            const SizedBox(height: 6),
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: Border.all(color: border, width: selected || isToday ? 2 : 1.3),
              ),
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (Widget child, Animation<double> animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.6, end: 1).animate(
                          CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
                        ),
                        child: child,
                      ),
                    );
                  },
                  child: trained
                      ? GlyphIcon(
                          key: ValueKey<String>('cell-icon-$weekdayIndex-$trained-$skipped'),
                          glyph: _planned == null ? kDayGlyphs.first : dayGlyphOf(_planned!),
                          size: 14,
                          color: p.onPrimary,
                        )
                      : skipped
                          ? Icon(
                              Icons.remove_circle_outline_rounded,
                              key: ValueKey<String>('cell-icon-$weekdayIndex-$trained-$skipped'),
                              size: 14,
                              color: p.slateMuted,
                            )
                          : rest
                              ? Icon(
                                  Icons.bedtime_rounded,
                                  key: ValueKey<String>('cell-icon-$weekdayIndex-$trained-$skipped'),
                                  size: 14,
                                  color: p.slateMuted,
                                )
                              : _planned != null
                                  ? GlyphIcon(
                                      key: ValueKey<String>('cell-icon-$weekdayIndex-$trained-$skipped'),
                                      glyph: dayGlyphOf(_planned!),
                                      size: 14,
                                      color: p.primary,
                                    )
                                  : Icon(
                                      Icons.more_horiz_rounded,
                                      key: ValueKey<String>('cell-icon-$weekdayIndex-$trained-$skipped'),
                                      size: 14,
                                      color: p.slateMuted,
                                    ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            SizedBox(
              height: 18,
              child: Text(
                _name.toUpperCase(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: T.label(
                  6.2,
                  rest ? p.slateMuted : p.slateSecondary,
                  spacing: 0.2,
                ),
              ),
            ),
            const SizedBox(height: 3),
            // The dot marks the real weekday, so the row lines up with today.
            Container(
              width: 3.5,
              height: 3.5,
              decoration: BoxDecoration(
                color: isToday ? p.primary : Colors.transparent,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MuscleChip extends StatelessWidget {
  const _MuscleChip({required this.id, required this.active, this.onTap});

  final String id;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Widget chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: active ? p.primary.withValues(alpha: 0.12) : p.subCard,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(
          color: active ? p.primary.withValues(alpha: 0.35) : p.hairline,
        ),
      ),
      child: Text(
        muscleLabelOf(id).toUpperCase(),
        style: T.label(7, active ? p.primary : p.slateMuted, spacing: 0.7),
      ),
    );
    if (onTap == null) return chip;
    return GestureDetector(
      key: ValueKey<String>('day-muscle-$id'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: chip,
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({
    required this.exercise,
    required this.checked,
    required this.onTap,
    required this.onCheck,
    required this.onMenu,
  });

  final Exercise exercise;
  final bool checked;
  final VoidCallback onTap;
  final VoidCallback onCheck;
  final VoidCallback onMenu;

  String get _subtitle {
    final String target = switch (exercise.mode) {
      'time' => '${exercise.reps} SEC',
      'distance' => '${exercise.reps} KM',
      _ => '${exercise.reps} REPS',
    };
    final List<String> muscles = exercise.muscles.isNotEmpty
        ? exercise.muscles
        : musclesForExercise(exercise.name);
    final String muscle = muscles.isEmpty ? '' : ' · ${muscleLabelOf(muscles.first).toUpperCase()}';
    return '${exercise.sets} × $target$muscle';
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: checked ? p.primary.withValues(alpha: 0.06) : p.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: checked ? p.primary.withValues(alpha: 0.3) : p.hairline,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 46,
                child: ExerciseArt(slug: exercise.art, height: 46, radius: 13),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      exercise.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.title(12.5, p.foreground),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.label(7.5, p.slateMuted, spacing: 0.9),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: ValueKey<String>('exercise-menu-${exercise.id}'),
                tooltip: 'Exercise options',
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                onPressed: onMenu,
                icon: Icon(Icons.more_vert_rounded, size: 18, color: p.slateMuted),
              ),
              GestureDetector(
                key: ValueKey<String>('train-exercise-check-${exercise.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: onCheck,
                child: Semantics(
                  button: true,
                  label: checked ? 'Mark ${exercise.name} undone' : 'Mark ${exercise.name} done',
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: checked ? p.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: checked ? p.primary : p.border, width: 1.4),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.check_rounded,
                        size: 17,
                        color: checked ? p.onPrimary : p.slateMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What one weekday can do: open its day, log it, and pick the icon its day
/// wears. Day status (trained, skip, sick…) belongs to the Consistency page.
class _WeekdaySheet extends StatefulWidget {
  const _WeekdaySheet({required this.date, required this.onOpenDay});

  final DateTime date;
  final ValueChanged<String> onOpenDay;

  @override
  State<_WeekdaySheet> createState() => _WeekdaySheetState();
}

class _WeekdaySheetState extends State<_WeekdaySheet> {
  WorkoutDay? _planned(AppState state) {
    final String? slot = state.routine.slotAt(widget.date.weekday - 1);
    if (slot == null || slot == Routine.rest) return null;
    for (final WorkoutDay day in state.workoutSplit.days) {
      if (day.id == slot) return day;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;
    final String key = dateKeyOf(widget.date);
    final WorkoutDay? planned = _planned(state);
    final WorkoutLog? log = state.workoutLogForDateKey(key);
    final bool rest = state.routine.isRestAt(widget.date.weekday - 1);

    return SheetFrame(
      title: weekdayDayMonth(widget.date),
      subtitle: rest
          ? 'No training planned'
          : planned == null
              ? 'Nothing planned'
              : '${planned.title} · ${planned.exercises.length} exercises',
      onClose: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (log != null) ...<Widget>[
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => showAppSheet<void>(
                  context: context,
                  builder: (BuildContext _) => SessionDetailSheet(log: log),
                ),
                child: Ink(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.primary.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.check_circle_rounded, size: 18, color: p.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text('SESSION LOGGED', style: T.label(8, p.primary, spacing: 1.3)),
                            const SizedBox(height: 3),
                            Text(log.dayTitle.toUpperCase(), style: T.title(12.5, p.foreground)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: p.primary),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (planned != null) ...<Widget>[
            PrimaryButton(
              label: 'Open this day',
              icon: Icons.arrow_forward_rounded,
              height: 50,
              fontSize: 10,
              onPressed: () {
                widget.onOpenDay(planned.id);
                Navigator.of(context).pop();
              },
            ),
            const SizedBox(height: 8),
            if (log == null)
              GlassButton(
                key: const ValueKey<String>('weekday-log'),
                label: 'Log this day',
                icon: Icons.local_fire_department_rounded,
                height: 46,
                color: p.primary.withValues(alpha: 0.1),
                textColor: p.primary,
                onPressed: () async {
                  final bool ok = await showConfirmSheet(
                    context,
                    title: 'Log ${planned.title}?',
                    message:
                        'This logs the planned exercises and counts the day as trained.',
                    confirmLabel: 'Log day',
                    icon: Icons.local_fire_department_rounded,
                  );
                  if (!ok || !context.mounted) return;
                  final WorkoutLog log = state.logWorkoutOn(planned, key);
                  await showSessionRecap(context, log);
                  if (!context.mounted) return;
                  Navigator.of(context).pop();
                },
              ),
            const SizedBox(height: 16),
          ],
          if (planned != null) ...<Widget>[
            Text('DAY ICON', style: T.label(8, p.slateMuted, spacing: 1.5)),
            const SizedBox(height: 4),
            Text(
              'SHOWS ON THE WEEK ROW AND THE DAY CARD.',
              style: T.label(7, p.slateMuted, spacing: 0.8),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final DayGlyph glyph in kDayGlyphs)
                  _GlyphButton(
                    glyph: glyph,
                    active: dayGlyphOf(planned).key == glyph.key,
                    onTap: () {
                      state.setDayIcon(planned.id, glyph.key);
                      setState(() {});
                    },
                  ),
              ],
            ),
            const SizedBox(height: 18),
          ] else ...<Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: p.subCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: p.hairline),
              ),
              child: Row(
                children: <Widget>[
                  Icon(Icons.bedtime_rounded, size: 18, color: p.slateSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'REST DAY',
                      style: T.label(8, p.slateSecondary, spacing: 1.1),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
          ],
          Text(
            'WHICH DAY RUNS THIS WEEKDAY',
            style: T.label(8, p.slateMuted, spacing: 1.5),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: <Widget>[
              for (final WorkoutDay day in state.workoutSplit.days)
                ChipButton(
                  key: ValueKey<String>('weekday-plan-${day.id}'),
                  label: day.title,
                  active: state.routine.slotAt(widget.date.weekday - 1) == day.id,
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  onTap: () {
                    state.assignWeekday(widget.date.weekday - 1, day.id);
                    Navigator.of(context).pop();
                  },
                ),
              ChipButton(
                key: const ValueKey<String>('weekday-plan-rest'),
                label: 'Rest',
                active: rest,
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                onTap: () {
                  state.assignWeekday(widget.date.weekday - 1, Routine.rest);
                  Navigator.of(context).pop();
                },
              ),
              ChipButton(
                key: const ValueKey<String>('weekday-plan-clear'),
                label: 'Clear',
                active: state.routine.slotAt(widget.date.weekday - 1) == null,
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                onTap: () {
                  state.assignWeekday(widget.date.weekday - 1, null);
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _GlyphButton extends StatelessWidget {
  const _GlyphButton({
    required this.glyph,
    required this.active,
    required this.onTap,
  });

  final DayGlyph glyph;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Semantics(
      button: true,
      selected: active,
      label: glyph.label,
      child: GestureDetector(
        key: ValueKey<String>('weekday-icon-${glyph.key}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 43,
          height: 43,
          decoration: BoxDecoration(
            color: active ? p.primary : p.subCard,
            shape: BoxShape.circle,
            border: Border.all(color: active ? p.primary : p.hairline),
          ),
          child: GlyphIcon(
            glyph: glyph,
            size: 19,
            color: active ? p.onPrimary : p.slateSecondary,
          ),
        ),
      ),
    );
  }
}

/// The day's comment, above the body map. A closed pinned note comes back on
/// the next visit; a closed one-off note is gone for good.
class _DayNote extends StatelessWidget {
  const _DayNote({
    required this.note,
    required this.pinned,
    required this.onDismiss,
  });

  final String note;
  final bool pinned;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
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
            child: Text(
              note,
              style: T.body(12.5, p.foreground, height: 1.45),
            ),
          ),
          IconButton(
            key: const ValueKey<String>('day-note-close'),
            tooltip: 'Close note',
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            onPressed: onDismiss,
            icon: Icon(Icons.close_rounded, size: 16, color: p.slateMuted),
          ),
        ],
      ),
    );
  }
}

enum _ExerciseAction { replace, moveUp, moveDown, remove }

/// One tidy sheet in place of the browser popup menu.
class _ExerciseMenuSheet extends StatelessWidget {
  const _ExerciseMenuSheet({required this.exercise});

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return SheetFrame(
      title: exercise.name,
      subtitle: 'Exercise options',
      onClose: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _MenuRow(
            key: const ValueKey<String>('exercise-menu-replace'),
            icon: Icons.swap_horiz_rounded,
            label: 'Replace exercise',
            detail: 'SWAP THE MOVEMENT, KEEP THE PLACE',
            onTap: () => Navigator.of(context).pop(_ExerciseAction.replace),
          ),
          const SizedBox(height: 8),
          _MenuRow(
            key: const ValueKey<String>('exercise-menu-up'),
            icon: Icons.arrow_upward_rounded,
            label: 'Move up',
            onTap: () => Navigator.of(context).pop(_ExerciseAction.moveUp),
          ),
          const SizedBox(height: 8),
          _MenuRow(
            key: const ValueKey<String>('exercise-menu-down'),
            icon: Icons.arrow_downward_rounded,
            label: 'Move down',
            onTap: () => Navigator.of(context).pop(_ExerciseAction.moveDown),
          ),
          const SizedBox(height: 16),
          _MenuRow(
            key: const ValueKey<String>('exercise-menu-remove'),
            icon: Icons.delete_outline_rounded,
            label: 'Remove from this day',
            detail: 'OR LONG-PRESS AND DRAG TO REORDER',
            danger: true,
            onTap: () => Navigator.of(context).pop(_ExerciseAction.remove),
          ),
          const SizedBox(height: 6),
          Text(
            'TIP · HOLD A ROW TO DRAG IT INTO A NEW PLACE',
            textAlign: TextAlign.center,
            style: T.label(7, p.slateMuted, spacing: 0.8),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.detail,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final String? detail;
  final bool danger;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Color tint = danger ? p.danger : p.primary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: p.isDark ? p.subCard : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.hairline),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 17, color: tint),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(label, style: T.title(12.5, danger ? p.danger : p.foreground)),
                    if (detail != null) ...<Widget>[
                      const SizedBox(height: 3),
                      Text(
                        detail!,
                        style: T.label(7, p.slateMuted, spacing: 0.8),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: p.slateMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// One exercise row that can be held and dragged into a new place.
class _DraggableExerciseRow extends StatefulWidget {
  const _DraggableExerciseRow({
    super.key,
    required this.width,
    required this.exercise,
    required this.checked,
    required this.onTap,
    required this.onCheck,
    required this.onMenu,
    required this.onDrop,
  });

  final double width;
  final Exercise exercise;
  final bool checked;
  final VoidCallback onTap;
  final VoidCallback onCheck;
  final VoidCallback onMenu;
  final ValueChanged<String> onDrop;

  @override
  State<_DraggableExerciseRow> createState() => _DraggableExerciseRowState();
}

class _DraggableExerciseRowState extends State<_DraggableExerciseRow> {
  bool _hover = false;

  Widget _row() => _ExerciseRow(
        exercise: widget.exercise,
        checked: widget.checked,
        onTap: widget.onTap,
        onCheck: widget.onCheck,
        onMenu: widget.onMenu,
      );

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return DragTarget<String>(
      onWillAcceptWithDetails: (DragTargetDetails<String> details) =>
          details.data != widget.exercise.id,
      onMove: (_) {
        if (!_hover) setState(() => _hover = true);
      },
      onLeave: (_) {
        if (_hover) setState(() => _hover = false);
      },
      onAcceptWithDetails: (DragTargetDetails<String> details) {
        setState(() => _hover = false);
        widget.onDrop(details.data);
      },
      builder: (
        BuildContext context,
        List<String?> candidate,
        List<dynamic> rejected,
      ) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              height: _hover ? 3 : 0,
              margin: EdgeInsets.only(bottom: _hover ? 5 : 0),
              decoration: BoxDecoration(
                color: p.primary,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            LongPressDraggable<String>(
              data: widget.exercise.id,
              delay: const Duration(milliseconds: 220),
              hapticFeedbackOnStart: true,
              feedback: SizedBox(
                width: widget.width,
                child: Material(
                  color: p.sheet,
                  elevation: 10,
                  shadowColor: p.foreground.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(20),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 170),
                    curve: Curves.easeOutBack,
                    builder: (
                      BuildContext context,
                      double value,
                      Widget? child,
                    ) =>
                        Transform.scale(scale: 1 + value * 0.04, child: child),
                    child: _row(),
                  ),
                ),
              ),
              childWhenDragging: Opacity(opacity: 0.3, child: _row()),
              child: _row(),
            ),
          ],
        );
      },
    );
  }
}

/// The drop strip under the last exercise: drag here to move a row to the end.
class _ExerciseListEnd extends StatefulWidget {
  const _ExerciseListEnd({required this.onDrop});

  final ValueChanged<String> onDrop;

  @override
  State<_ExerciseListEnd> createState() => _ExerciseListEndState();
}

class _ExerciseListEndState extends State<_ExerciseListEnd> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return DragTarget<String>(
      onWillAcceptWithDetails: (_) {
        if (!_hover) setState(() => _hover = true);
        return true;
      },
      onLeave: (_) {
        if (_hover) setState(() => _hover = false);
      },
      onAcceptWithDetails: (DragTargetDetails<String> details) {
        setState(() => _hover = false);
        widget.onDrop(details.data);
      },
      builder: (
        BuildContext context,
        List<String?> candidate,
        List<dynamic> rejected,
      ) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: _hover ? 22 : 12,
          margin: const EdgeInsets.only(bottom: 4),
          decoration: BoxDecoration(
            color: _hover ? p.primary.withValues(alpha: 0.1) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: _hover
              ? Center(
                  child: Text(
                    'DROP TO MOVE TO THE END',
                    style: T.label(7, p.primary, spacing: 1),
                  ),
                )
              : null,
        );
      },
    );
  }
}

class _SplitSetup extends StatefulWidget {
  const _SplitSetup({required this.weeklyGoal, required this.onCreate});

  final int weeklyGoal;
  final ValueChanged<List<String>> onCreate;

  @override
  State<_SplitSetup> createState() => _SplitSetupState();
}

class _SplitSetupState extends State<_SplitSetup> {
  bool _automatic = true;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final int goal = widget.weeklyGoal.clamp(1, 7);
    final List<String> automatic = planForWeeklyGoal(goal);
    final DateTime weekStart = startOfWeek(DateTime.now());

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 32),
      child: CenteredBody(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('TRAINING', style: T.label(8.5, p.slateMuted, spacing: 2)),
            const SizedBox(height: 4),
            Text('Build your week', style: T.display(28, p.foreground, spacing: -0.9)),
            const SizedBox(height: 6),
            Text(
              'Pick a split, then pick the exercises for each day. Rest days come free.',
              style: T.body(12.5, p.slateMuted, height: 1.45),
            ),
            const SizedBox(height: 18),
            GymCard(
              radius: 28,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _SplitModeToggle(
                    automatic: _automatic,
                    onChanged: (bool value) => setState(() => _automatic = value),
                  ),
                  const SizedBox(height: 16),
                  if (_automatic) ...<Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                      decoration: BoxDecoration(
                        color: p.primary.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.primary.withValues(alpha: 0.18)),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(Icons.flag_rounded, size: 16, color: p.primary),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'YOUR GOAL · $goal SESSION${goal == 1 ? '' : 'S'} A WEEK',
                              style: T.label(8.5, p.primary, spacing: 1.1),
                            ),
                          ),
                          Text('FROM SETUP', style: T.label(7, p.slateMuted, spacing: 0.8)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _WeekPreview(weekStart: weekStart, days: automatic),
                    const SizedBox(height: 16),
                    PrimaryButton(
                      label: 'Build my week',
                      height: 52,
                      fontSize: 10.5,
                      onPressed: () => widget.onCreate(automatic),
                    ),
                  ] else ...<Widget>[
                    _WeekPreview(weekStart: weekStart, days: const <String>[]),
                    const SizedBox(height: 16),
                    for (final _SplitTemplate template in _splitTemplates) ...<Widget>[
                      _TemplateCard(
                        template: template,
                        days: goal,
                        onTap: () =>
                            widget.onCreate(expandDayNames(template.pattern, goal)),
                      ),
                      const SizedBox(height: 9),
                    ],
                    TextButton(
                      onPressed: () => widget.onCreate(<String>[
                        for (int i = 1; i <= goal; i++) 'Day $i',
                      ]),
                      child: Text(
                        'START FROM BLANK · $goal DAYS',
                        style: T.label(9, p.slateMuted, spacing: 1.5),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekPreview extends StatelessWidget {
  const _WeekPreview({required this.weekStart, required this.days});

  final DateTime weekStart;
  final List<String> days;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    // Manual setup starts with no plan, so every weekday reads REST until the
    // user picks a template; an empty list must not be indexed.
    final List<int> training = days.isEmpty
        ? const <int>[]
        : (Routine.restSpread[days.length.clamp(0, 7)] ?? Routine.restSpread[7]!);
    return Column(
      children: <Widget>[
        for (int i = 0; i < 7; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 42,
                  child: Text(
                    weekdayShort(weekStart.add(Duration(days: i))).toUpperCase(),
                    style: T.label(8, p.slateMuted, spacing: 1),
                  ),
                ),
                Expanded(
                  child: Text(
                    training.contains(i)
                        ? days[training.indexOf(i)].toUpperCase()
                        : 'REST',
                    style: T.label(
                      8.5,
                      training.contains(i) ? p.foreground : p.slateMuted,
                      spacing: 0.8,
                    ),
                  ),
                ),
                training.contains(i)
                    ? GlyphIcon(
                        glyph: glyphFor(glyphKeyForIndex(training.indexOf(i))),
                        size: 13,
                        color: p.primary,
                      )
                    : Icon(
                        Icons.bedtime_rounded,
                        size: 13,
                        color: p.slateMuted,
                      ),
              ],
            ),
          ),
      ],
    );
  }
}

class _SplitModeToggle extends StatelessWidget {
  const _SplitModeToggle({required this.automatic, required this.onChanged});

  final bool automatic;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.subCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: <Widget>[
          _ModeButton(
            label: 'Automatic',
            selected: automatic,
            onTap: () => onChanged(true),
          ),
          _ModeButton(
            label: 'Manual',
            selected: !automatic,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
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
    return Expanded(
      child: GestureDetector(
        key: ValueKey<String>('setup-mode-${label.toLowerCase()}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? p.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label.toUpperCase(),
            textAlign: TextAlign.center,
            style: T.label(9, selected ? p.onPrimary : p.slateMuted, spacing: 1.2),
          ),
        ),
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({
    required this.template,
    required this.days,
    required this.onTap,
  });

  final _SplitTemplate template;
  final int days;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: p.subCard,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: p.hairline),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(template.name.toUpperCase(), style: T.title(12.5, p.foreground)),
                    const SizedBox(height: 4),
                    Text(
                      expandDayNames(template.pattern, days).join(' → ').toUpperCase(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: T.label(7.5, p.slateMuted, spacing: 1.1),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text('$days DAYS', style: T.label(8, p.primary, spacing: 1)),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: p.slateMuted),
            ],
          ),
        ),
      ),
    );
  }
}
