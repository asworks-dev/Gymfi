// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

/// Split suggestions tied to the weekly session count chosen in onboarding.
///
/// Every plan returns exactly [weeklyGoal] training days: a "4 sessions a week"
/// goal builds four day chips, not three defaults plus a rest day.
library;

/// Repeats a base pattern until it fills [count] days, adding A/B cycle
/// suffixes when the same name would appear twice.
List<String> expandDayNames(List<String> pattern, int count) {
  if (pattern.isEmpty || count <= 0) return const <String>[];
  final int cycles = (count / pattern.length).ceil();
  return <String>[
    for (int i = 0; i < count; i++)
      cycles > 1
          ? '${pattern[i % pattern.length]} ${String.fromCharCode(65 + i ~/ pattern.length)}'
          : pattern[i % pattern.length],
  ];
}

/// The "just build it for me" week for a given session goal.
List<String> planForWeeklyGoal(int weeklyGoal) {
  final int days = weeklyGoal.clamp(1, 7);
  return switch (days) {
    1 => const <String>['Full Body'],
    2 => expandDayNames(const <String>['Full Body'], 2),
    3 => const <String>['Push Day', 'Pull Day', 'Leg Day'],
    4 => expandDayNames(const <String>['Upper Body', 'Lower Body'], 4),
    5 => const <String>[
        'Push Day',
        'Pull Day',
        'Leg Day',
        'Upper Body',
        'Lower Body',
      ],
    6 => expandDayNames(const <String>['Push Day', 'Pull Day', 'Leg Day'], 6),
    _ => const <String>[
        'Push Day',
        'Pull Day',
        'Leg Day',
        'Upper Body',
        'Lower Body',
        'Full Body',
        'Arms & Core',
      ],
  };
}
