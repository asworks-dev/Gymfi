// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/models/routine.dart';

void main() {
  test('four sessions read upper, lower, rest, upper, lower, rest, rest', () {
    final Routine routine =
        Routine.fromDayIds(<String>['upper', 'lower', 'upper2', 'lower2']);
    expect(routine.slots, <String?>[
      'upper',
      'lower',
      Routine.rest,
      'upper2',
      'lower2',
      Routine.rest,
      Routine.rest,
    ]);
  });

  test('five sessions rest in the middle and on Sunday', () {
    final Routine routine = Routine.fromDayIds(<String>['a', 'b', 'c', 'd', 'e']);
    expect(routine.trainingDayCount, 5);
    expect(routine.isRestAt(3), isTrue);
    expect(routine.isRestAt(6), isTrue);
    expect(routine.slotAt(0), 'a');
    expect(routine.slotAt(1), 'b');
    expect(routine.slotAt(4), 'd');
  });

  test('swapping two weekdays only moves their plans', () {
    final Routine routine = Routine.fromDayIds(<String>['a', 'b']);
    final Routine swapped = routine.swapped(0, 6);
    expect(swapped.slotAt(0), Routine.rest);
    expect(swapped.slotAt(6), 'a');
    expect(swapped.slotAt(3), 'b');
  });

  test('assigning a weekday replaces only that slot', () {
    final Routine routine =
        Routine.empty.assign(2, 'legs').assign(3, Routine.rest);
    expect(routine.slotAt(2), 'legs');
    expect(routine.isRestAt(3), isTrue);
    expect(routine.slotAt(0), isNull);
    expect(routine.isPlanned, isTrue);
  });

  test('routine json round trips', () {
    final Routine routine = Routine.fromDayIds(<String>['a']).assign(4, 'b');
    final Routine copy = Routine.fromJson(routine.toJson());
    expect(copy.slots, routine.slots);
  });
}
