// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../models/session_draft.dart';
import '../models/workout.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'app_sheet.dart';
import 'common.dart';

/// A small yes/no sheet in the app's own chrome, used before a step that
/// changes the history.
Future<bool> showConfirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  IconData icon = Icons.check_circle_outline_rounded,
  bool danger = false,
}) async {
  final AppColors p = context.palette;
  final bool? result = await showAppSheet<bool>(
    context: context,
    builder: (BuildContext sheetContext) => SheetFrame(
      title: title,
      onClose: () => Navigator.of(sheetContext).pop(false),
      bodyPadding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: (danger ? p.danger : p.primary).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 20, color: danger ? p.danger : p.primary),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Text(
                  message,
                  style: T.body(12.5, p.slateSecondary, height: 1.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            key: const ValueKey<String>('confirm-sheet-ok'),
            label: confirmLabel,
            height: 54,
            fontSize: 10.5,
            onPressed: () => Navigator.of(sheetContext).pop(true),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.of(sheetContext).pop(false),
            child: Text('CANCEL', style: T.label(9, p.slateMuted, spacing: 1.3)),
          ),
        ],
      ),
    ),
  );
  return result ?? false;
}

/// Marks an exercise done, or takes the mark back. With sets left unticked it
/// asks first and then ticks every set, because marking the row means the whole
/// exercise counts. Returns true when the check changed, so the caller can
/// close its sheet.
Future<bool> toggleExerciseDone(
  BuildContext context,
  AppState state,
  WorkoutDay day,
  Exercise exercise,
) async {
  if (state.isDraftChecked(day, exercise)) {
    state.toggleDraftCheck(day, exercise);
    return true;
  }
  final List<SetEntry> rows = state.setsFor(day, exercise);
  final int doneSets = rows.where((SetEntry entry) => entry.done).length;
  if (doneSets < rows.length) {
    // The rule is explained once a day; after that a checkpoint just marks.
    if (!state.draftFor(day).markAllTold) {
      final bool ok = await showConfirmSheet(
        context,
        title: 'Mark ${exercise.name} done?',
        message:
            'All ${rows.length} sets will count as complete and the exercise goes into today\'s log. The rest of today\'s checkpoints mark straight away.',
        confirmLabel: 'Mark all done',
      );
      if (!ok) return false;
      state.acknowledgeMarkAll(day);
    }
    for (int i = 0; i < rows.length; i++) {
      if (!rows[i].done) {
        state.updateDraftSet(day, exercise, i, done: true);
      }
    }
  }
  // Ticking the last set already checks the exercise, so only add the check
  // when it is still missing.
  if (!state.isDraftChecked(day, exercise)) {
    state.toggleDraftCheck(day, exercise);
  }
  return true;
}
