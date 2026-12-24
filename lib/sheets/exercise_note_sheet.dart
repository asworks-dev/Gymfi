// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';

/// What the note editor returns: the text, whether it stays, or `removed`.
class ExerciseNoteResult {
  const ExerciseNoteResult(this.text, {required this.pinned, this.removed = false});

  final String text;
  final bool pinned;
  final bool removed;
}

Future<ExerciseNoteResult?> showExerciseNoteSheet(
  BuildContext context, {
  required String initial,
  required bool initialPinned,
}) {
  return showAppSheet<ExerciseNoteResult>(
    context: context,
    builder: (BuildContext _) =>
        ExerciseNoteSheet(initial: initial, initialPinned: initialPinned),
  );
}

/// A tip for one exercise: "hands closer next time", a seat height, a cable
/// setting. It can stay on the exercise or show once and go away.
class ExerciseNoteSheet extends StatefulWidget {
  const ExerciseNoteSheet({
    super.key,
    required this.initial,
    required this.initialPinned,
  });

  final String initial;
  final bool initialPinned;

  @override
  State<ExerciseNoteSheet> createState() => _ExerciseNoteSheetState();
}

class _ExerciseNoteSheetState extends State<ExerciseNoteSheet> {
  late final TextEditingController _text =
      TextEditingController(text: widget.initial);
  late bool _pinned = widget.initialPinned;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final String text = _text.text.trim();
    if (text.isEmpty) {
      Navigator.of(context).pop(
        const ExerciseNoteResult('', pinned: true, removed: true),
      );
      return;
    }
    Navigator.of(context).pop(ExerciseNoteResult(text, pinned: _pinned));
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;

    return SheetFrame(
      title: widget.initial.isEmpty ? 'New note' : 'Edit note',
      subtitle: 'A tip for this exercise',
      onClose: () => Navigator.of(context).pop(),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          PrimaryButton(
            key: const ValueKey<String>('exercise-note-save'),
            label: 'Save note',
            icon: Icons.check_rounded,
            height: 54,
            fontSize: 10.5,
            onPressed: _save,
          ),
          if (widget.initial.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            TextButton(
              key: const ValueKey<String>('exercise-note-delete'),
              onPressed: () => Navigator.of(context).pop(
                const ExerciseNoteResult('', pinned: true, removed: true),
              ),
              child: Text(
                'DELETE NOTE',
                style: T.label(9, p.danger, spacing: 1.3),
              ),
            ),
          ],
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const FieldLabel('Your note'),
          const SizedBox(height: 8),
          TextFormField(
            key: const ValueKey<String>('exercise-note-text'),
            controller: _text,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            style: T.body(13, p.foreground, height: 1.45),
            cursorColor: p.primary,
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: p.isDark ? p.field : Colors.white,
              hintText: 'e.g. Hands a bit closer next time',
              hintStyle: T.body(12.5, p.slateMuted),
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
          if (_error != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(_error!, style: T.label(8.5, p.danger, spacing: 0.6)),
          ],
          const SizedBox(height: 18),
          const FieldLabel('When to show it'),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              ChipButton(
                key: const ValueKey<String>('exercise-note-every'),
                label: 'Every time',
                active: _pinned,
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                onTap: () => setState(() => _pinned = true),
              ),
              const SizedBox(width: 8),
              ChipButton(
                key: const ValueKey<String>('exercise-note-once'),
                label: 'Next time only',
                active: !_pinned,
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                onTap: () => setState(() => _pinned = false),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _pinned
                ? 'SHOWS EVERY TIME THIS EXERCISE COMES UP.'
                : 'SHOWS ON THE NEXT VISIT, THEN GOES AWAY.',
            style: T.label(7, p.slateMuted, spacing: 0.8),
          ),
        ],
      ),
    );
  }
}
