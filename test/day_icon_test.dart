// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/util/day_icon.dart';

void main() {
  test('the picker offers the six supplied gym glyphs', () {
    expect(
      kDayGlyphs.map((DayGlyph glyph) => glyph.key).toList(),
      <String>[
        'dumbbell',
        'gymnastics',
        'boxing',
        'run',
        'barbell',
        'lifter',
        'pullup',
        'bike',
        'power',
        'gym_bag',
        'home_gym',
        'barbell_hold',
        'rest',
      ],
    );
    expect(
      kDayGlyphs.where((DayGlyph glyph) => glyph.asset != null).length,
      6,
    );
    for (final DayGlyph glyph in kDayGlyphs) {
      if (glyph.asset != null) {
        expect(glyph.asset, startsWith('assets/glyphs/'));
        expect(glyph.asset, endsWith('.png'));
      } else {
        expect(glyph.icon, isNotNull, reason: '${glyph.key} needs an icon');
      }
      expect(glyph.label.trim(), isNotEmpty);
    }
  });

  test('the five dropped glyphs fall back to the dumbbell', () {
    for (final String gone in <String>[
      'scale',
      'timed',
      'heart',
      'speed',
      'distance',
    ]) {
      expect(glyphFor(gone).key, 'dumbbell', reason: gone);
    }
  });

  test('the older keys still map onto a glyph that exists', () {
    final Set<String> keys =
        kDayGlyphs.map((DayGlyph glyph) => glyph.key).toSet();
    for (final String old in <String>[
      'push',
      'pull',
      'legs',
      'upper',
      'arms',
      'core',
      'cardio',
      'burn',
    ]) {
      expect(keys, contains(glyphFor(old).key), reason: old);
    }
    expect(glyphFor('cardio').key, 'bike');
    expect(glyphFor('barbell_hold').key, 'barbell_hold');
  });

  test('a built week wears the default gym marks in order', () {
    expect(
      <String>[for (int i = 0; i < 6; i++) glyphKeyForIndex(i)],
      <String>[
        'dumbbell',
        'barbell',
        'barbell_hold',
        'lifter',
        'home_gym',
        'gym_bag',
      ],
    );
    expect(glyphKeyForIndex(6), 'dumbbell');
    expect(glyphFor(glyphKeyForIndex(2)).label, 'Barbell hold');
  });

  test('every automatic glyph is a real pick', () {
    final Set<String> keys =
        kDayGlyphs.map((DayGlyph glyph) => glyph.key).toSet();
    for (final String key in kAutoGlyphs) {
      expect(keys, contains(key));
    }
    expect(glyphFor(glyphKeyForTitle('Rest day')).key, 'rest');
  });
}
