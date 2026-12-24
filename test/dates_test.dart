// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/util/dates.dart';

void main() {
  group('date search', () {
    test('an empty query keeps every photo', () {
      expect(dateMatchesQuery('2026-12-11', ''), isTrue);
      expect(dateMatchesQuery('2026-12-11', '   '), isTrue);
    });

    test('a full date matches in either written order', () {
      expect(dateMatchesQuery('2026-12-11', '2026-12-11'), isTrue);
      expect(dateMatchesQuery('2026-12-11', 'dec 11'), isTrue);
      expect(dateMatchesQuery('2026-12-11', 'December 11'), isTrue);
      expect(dateMatchesQuery('2026-12-11', '11 dec'), isTrue);
      expect(dateMatchesQuery('2026-12-11', '11 December'), isTrue);
    });

    test('a numeric day and month does not need a year', () {
      expect(dateMatchesQuery('2026-12-11', '11/12'), isTrue);
      expect(dateMatchesQuery('2026-12-11', '12/11/2026'), isTrue);
      expect(dateMatchesQuery('2026-12-11', '2026-12'), isTrue);
    });

    test('a month name finds every photo in that month', () {
      expect(dateMatchesQuery('2026-12-11', 'dec'), isTrue);
      expect(dateMatchesQuery('2026-12-01', 'december'), isTrue);
      expect(dateMatchesQuery('2026-11-02', 'dec'), isFalse);
    });

    test('a wrong day or month is rejected', () {
      expect(dateMatchesQuery('2026-12-11', 'dec 12'), isFalse);
      expect(dateMatchesQuery('2026-12-11', 'jan'), isFalse);
      expect(dateMatchesQuery('2026-12-11', '2025'), isFalse);
    });

    test('month keys group photos by year and month', () {
      expect(monthKeyOf('2026-12-11'), '2026-12');
      expect(monthKeyOf('2026-11-02'), '2026-11');
    });
  });
}
