// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/util/ring_geometry.dart';
import 'package:gymfi_flutter/util/split_plans.dart';
import 'package:gymfi_flutter/util/units.dart';

void main() {
  group('unit normalisation', () {
    test('accepts kg, lb and lbs', () {
      expect(normaliseUnit('KG'), 'kg');
      expect(normaliseUnit('lb'), 'lb');
      expect(normaliseUnit('lbs'), 'lb');
      expect(normaliseUnit(''), 'kg');
    });

    test('converts pounds to kilograms and back', () {
      expect(toKg(220.462262, 'lb'), closeTo(100, 0.001));
      expect(fromKg(100, 'lb'), closeTo(220.462262, 0.001));
      expect(toKg(80, 'kg'), 80);
    });
  });

  group('display formatting', () {
    test('height is cm in metric and feet/inches in imperial', () {
      expect(formatHeight(175, 'kg'), '175 cm');
      expect(formatHeight(175, 'lb'), '5′9″');
      expect(formatHeight(183, 'lb'), '6′0″');
    });

    test('weight uses one decimal only when needed', () {
      expect(formatWeight(80, 'kg'), '80 kg');
      expect(formatWeight(75, 'lb'), '165.3 lb');
    });
  });

  group('target suggestions', () {
    test('maintain uses 30 kcal/kg and 1.8 g/kg', () {
      expect(suggestedCalories(75, 'maintain'), 2250);
      expect(suggestedProtein(75, 'maintain'), 135);
    });

    test('lose and build shift the starting point', () {
      expect(suggestedCalories(75, 'lose'), 1950);
      expect(suggestedProtein(75, 'lose'), 150);
      expect(suggestedCalories(75, 'build'), 2550);
      expect(suggestedProtein(75, 'build'), 135);
    });

    test('recomposition sits just under maintenance', () {
      expect(suggestedCalories(75, 'recomp'), 2100);
      expect(suggestedProtein(75, 'recomp'), 150);
      expect(goalLabel('recomp'), 'Recomposition');
      expect(goalBlurb('recomp'), isNotEmpty);
    });

    test('labels are stable', () {
      expect(goalLabel('lose'), 'Lose fat');
      expect(goalLabel('build'), 'Build muscle');
      expect(goalLabel('maintain'), 'Maintain');
      expect(sexLabel('female'), 'Female');
    });
  });

  group('weekly ring', () {
    test('ring segments leave a visible gap between their round caps', () {
      const double stroke = 12;
      const double radius = 86;
      final List<RingSegment> segments =
          weekRingSegments(stroke: stroke, radius: radius);

      expect(segments, hasLength(7));
      expect(segments.every((RingSegment s) => s.sweep > 0), isTrue);

      // The visible gap is what remains after both round caps paint past the
      // arc ends. The old fixed 0.12 rad gap came out negative at this size.
      for (int i = 0; i < segments.length; i++) {
        final RingSegment current = segments[i];
        final RingSegment next = segments[(i + 1) % segments.length];
        double gap = next.start - (current.start + current.sweep);
        if (gap < 0) gap += 3.141592653589793 * 2;
        expect(gap * radius - stroke, closeTo(9, 0.001));
      }
    });

    test('ring refuses a radius that cannot hold the gap', () {
      expect(weekRingSegments(stroke: 40, radius: 5), isEmpty);
    });
  });

  group('split plans', () {
    test('split plan matches the weekly goal', () {
      for (int goal = 1; goal <= 7; goal++) {
        final List<String> plan = planForWeeklyGoal(goal);
        expect(plan, hasLength(goal), reason: 'goal $goal');
        expect(plan.toSet(), hasLength(goal), reason: 'duplicate day at $goal');
      }
    });

    test('templates expand to the weekly goal', () {
      expect(
        expandDayNames(const <String>['Upper Body', 'Lower Body'], 4),
        <String>[
          'Upper Body A',
          'Lower Body A',
          'Upper Body B',
          'Lower Body B',
        ],
      );
      expect(
        expandDayNames(const <String>['Push Day', 'Pull Day', 'Leg Day'], 2),
        <String>['Push Day', 'Pull Day'],
      );
      expect(
        expandDayNames(const <String>['Full Body Session'], 3),
        hasLength(3),
      );
    });
  });
}
