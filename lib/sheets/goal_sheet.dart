// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/units.dart';
import '../widgets/app_sheet.dart';

/// Picks the goal from the Stats card. Returns the chosen goal, or null when
/// the sheet is closed without a pick.
Future<String?> showGoalSheet(
  BuildContext context, {
  required String selected,
}) {
  return showAppSheet<String>(
    context: context,
    builder: (BuildContext _) => _GoalSheet(selected: selected),
  );
}

class _GoalSheet extends StatelessWidget {
  const _GoalSheet({required this.selected});

  final String selected;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return SheetFrame(
      title: 'Your goal',
      subtitle: 'What you are working for',
      onClose: () => Navigator.of(context).pop(),
      bodyPadding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        children: <Widget>[
          for (final String goal in const <String>[
            'lose',
            'maintain',
            'build',
            'recomp',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => Navigator.of(context).pop(goal),
                  child: Ink(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: selected == goal
                          ? p.primary.withValues(alpha: 0.08)
                          : p.card,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: selected == goal ? p.primary : p.border,
                        width: selected == goal ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: selected == goal
                                ? p.primary
                                : p.primary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            _goalIcon(goal),
                            size: 20,
                            color: selected == goal ? p.onPrimary : p.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(goalLabel(goal), style: T.title(14, p.foreground)),
                              const SizedBox(height: 3),
                              Text(
                                goalBlurb(goal).toUpperCase(),
                                style: T.label(8, p.slateMuted, spacing: 1.1),
                              ),
                            ],
                          ),
                        ),
                        if (selected == goal)
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: p.primary,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.check_rounded, size: 14, color: p.onPrimary),
                          ),
                      ],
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

IconData _goalIcon(String goal) => switch (goal) {
      'lose' => Icons.south_rounded,
      'build' => Icons.north_rounded,
      'recomp' => Icons.swap_vert_rounded,
      _ => Icons.monitor_weight_outlined,
    };
