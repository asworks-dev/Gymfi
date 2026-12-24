// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'json_helpers.dart';

/// Which split day each weekday runs, Monday first.
///
/// A slot holds a [WorkoutDay] id, [Routine.rest] for an automatic rest day, or
/// null when nothing is planned for that weekday.
class Routine {
  const Routine(this.slots);

  final List<String?> slots;

  static const String rest = 'rest';

  static const Routine empty =
      Routine(<String?>[null, null, null, null, null, null, null]);

  bool get isPlanned => slots.any((String? slot) => slot != null);

  String? slotAt(int weekdayIndex) =>
      weekdayIndex < 0 || weekdayIndex >= slots.length ? null : slots[weekdayIndex];

  bool isRestAt(int weekdayIndex) => slotAt(weekdayIndex) == rest;

  int get trainingDayCount => slots.where((String? s) => s != null && s != rest).length;

  Routine copyWith({List<String?>? slots}) => Routine(slots ?? this.slots);

  Routine assign(int weekdayIndex, String? value) {
    if (weekdayIndex < 0 || weekdayIndex >= 7) return this;
    final List<String?> next = List<String?>.of(slots);
    while (next.length < 7) {
      next.add(null);
    }
    next[weekdayIndex] = value;
    return Routine(next);
  }

  /// Weekdays that train for a given session count. Rest fills the middle and
  /// the weekend, so four sessions read Upper, Lower, rest, Upper, Lower, rest,
  /// rest instead of four days in a row.
  static const Map<int, List<int>> restSpread = <int, List<int>>{
    1: <int>[0],
    2: <int>[0, 3],
    3: <int>[0, 2, 4],
    4: <int>[0, 1, 3, 4],
    5: <int>[0, 1, 2, 4, 5],
    6: <int>[0, 1, 2, 3, 4, 5],
    7: <int>[0, 1, 2, 3, 4, 5, 6],
  };

  /// Fills the week from a day-id order with rest spread between the sessions,
  /// so a routine always covers Monday to Sunday.
  static Routine fromDayIds(List<String> dayIds) {
    final List<String?> slots = <String?>[for (int i = 0; i < 7; i++) Routine.rest];
    final List<int> weekdays =
        restSpread[dayIds.length.clamp(0, 7)] ?? restSpread[7]!;
    for (int i = 0; i < dayIds.length && i < weekdays.length; i++) {
      slots[weekdays[i]] = dayIds[i];
    }
    return Routine(slots);
  }

  /// Swaps what two weekdays run, used by the drag on the week row.
  Routine swapped(int a, int b) {
    if (a == b || a < 0 || b < 0 || a >= 7 || b >= 7) return this;
    final List<String?> next =
        List<String?>.generate(7, (int i) => i < slots.length ? slots[i] : null);
    final String? held = next[a];
    next[a] = next[b];
    next[b] = held;
    return Routine(next);
  }

  factory Routine.fromJson(Map<String, dynamic> json) {
    final List<String?> slots = <String?>[for (int i = 0; i < 7; i++) null];
    final Object? raw = json['slots'];
    if (raw is List) {
      for (int i = 0; i < 7 && i < raw.length; i++) {
        final String value = jStr(raw[i]);
        slots[i] = value.isEmpty ? null : value;
      }
    }
    return Routine(slots);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'slots': <String>[for (final String? slot in slots) slot ?? ''],
      };
}
