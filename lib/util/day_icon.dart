// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../models/workout.dart';

/// One icon a training day can wear on the week row and the day card. A glyph
/// carries either a Material icon or one of the supplied PNG glyphs.
class DayGlyph {
  const DayGlyph(this.key, this.label, {this.icon, this.asset})
      : assert(icon != null || asset != null, 'a glyph needs an icon or an asset');

  final String key;
  final String label;
  final IconData? icon;
  final String? asset;
}

/// The picker order: only gym and training glyphs, no ball sports or yoga.
const List<DayGlyph> kDayGlyphs = <DayGlyph>[
  DayGlyph('dumbbell', 'Dumbbell', icon: Icons.fitness_center_rounded),
  DayGlyph('gymnastics', 'Gymnastics', icon: Icons.sports_gymnastics_rounded),
  DayGlyph('boxing', 'Boxing', icon: Icons.sports_mma_rounded),
  DayGlyph('run', 'Run', icon: Icons.directions_run_rounded),
  DayGlyph('barbell', 'Barbell', asset: 'assets/glyphs/barbell.png'),
  DayGlyph('lifter', 'Weightlifting', asset: 'assets/glyphs/lifter.png'),
  DayGlyph('pullup', 'Pull-up', asset: 'assets/glyphs/pullup.png'),
  DayGlyph('bike', 'Bike', icon: Icons.directions_bike_rounded),
  DayGlyph('power', 'Power', icon: Icons.bolt_rounded),
  DayGlyph('gym_bag', 'Gym bag', asset: 'assets/glyphs/gym_bag.png'),
  DayGlyph('home_gym', 'Home gym', asset: 'assets/glyphs/home_gym.png'),
  DayGlyph('barbell_hold', 'Barbell hold', asset: 'assets/glyphs/barbell_hold.png'),
  DayGlyph('rest', 'Rest', icon: Icons.bedtime_rounded),
];

/// Keys a day may still hold from an earlier build. They map onto the glyph
/// that replaced them, so an old pick does not fall back to the dumbbell.
/// The five glyphs that were dropped from the picker (weigh-in, timed, heart
/// rate, speed, distance) have no replacement and fall back to the dumbbell.
const Map<String, String> _olderKeys = <String, String>{
  'push': 'dumbbell',
  'pull': 'gymnastics',
  'legs': 'run',
  'upper': 'gymnastics',
  'arms': 'dumbbell',
  'core': 'gymnastics',
  'cardio': 'bike',
  'burn': 'power',
};

/// The glyph for a stored key; unknown keys fall back to the dumbbell.
DayGlyph glyphFor(String key) {
  final String wanted = _olderKeys[key] ?? key;
  for (final DayGlyph glyph in kDayGlyphs) {
    if (glyph.key == wanted) return glyph;
  }
  return kDayGlyphs.first;
}

/// The glyphs a day wears until the user picks one: the diagonal dumbbell, the
/// flat bar, the deadlift, the overhead press, the kettlebell and the gym bag.
/// Every other glyph is a manual pick.
const List<String> kAutoGlyphs = <String>[
  'dumbbell',
  'barbell',
  'barbell_hold',
  'lifter',
  'home_gym',
  'gym_bag',
];

/// The glyph a training day gets by default. The week setup preview and the
/// built week both call this, so the preview never promises another mark.
String glyphKeyForIndex(int index) => kAutoGlyphs[index % kAutoGlyphs.length];

/// A sensible glyph for a day the user never picked one for. Only the three
/// main gym glyphs are used, spread over the days so a week is not all
/// dumbbells. A day named as a rest day keeps the moon.
String glyphKeyForTitle(String title) {
  if (title.toLowerCase().contains('rest')) return 'rest';
  int hash = 0;
  for (final int code in title.codeUnits) {
    hash = (hash * 31 + code) & 0x7fffffff;
  }
  return kAutoGlyphs[hash % kAutoGlyphs.length];
}

/// The icon a day shows: its own pick, or one guessed from its name.
DayGlyph dayGlyphOf(WorkoutDay day) =>
    glyphFor(day.icon.isEmpty ? glyphKeyForTitle(day.title) : day.icon);
