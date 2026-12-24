// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Heat tones for the activity grid and the muscle map. The reference app had
/// four; the user asked for green, blue and gray.
const List<String> kHeatTones = <String>['green', 'blue', 'gray'];

String heatToneLabel(String tone) => switch (tone) {
      'blue' => 'Blue',
      'gray' => 'Gray',
      _ => 'Green',
    };

String normaliseHeatTone(String? tone) {
  final String value = (tone ?? '').trim().toLowerCase();
  return kHeatTones.contains(value) ? value : 'green';
}

const Map<String, List<Color>> _darkRamps = <String, List<Color>>{
  'green': <Color>[Color(0xFF1B4B2C), Color(0xFF2C7A44), Color(0xFF3FA95C), Color(0xFF63D67F)],
  'blue': <Color>[Color(0xFF1E3A5C), Color(0xFF2C5E96), Color(0xFF3D86C9), Color(0xFF6EB4F0)],
  'gray': <Color>[Color(0xFF3A3A3A), Color(0xFF5E5E5E), Color(0xFF8C8C8C), Color(0xFFD8D8D8)],
};

const Map<String, List<Color>> _lightRamps = <String, List<Color>>{
  'green': <Color>[Color(0xFFBBD9BE), Color(0xFF7FB88A), Color(0xFF488C58), Color(0xFF255E32)],
  'blue': <Color>[Color(0xFFBACFE8), Color(0xFF7EA5D2), Color(0xFF3F74AE), Color(0xFF1F4876)],
  'gray': <Color>[Color(0xFFCFC8BC), Color(0xFF9C958A), Color(0xFF6B655C), Color(0xFF3A352F)],
};

/// Four steps, lightest to strongest.
List<Color> heatRamp(AppColors p, String tone) {
  final Map<String, List<Color>> table = p.isDark ? _darkRamps : _lightRamps;
  return table[normaliseHeatTone(tone)]!;
}

/// Empty cells still have to be visible against the card in both themes; pure
/// black-on-black made the dark grid disappear.
Color heatEmpty(AppColors p) =>
    p.isDark ? const Color(0xFF232323) : const Color(0xFFE7ECF0);

Color heatCellColor(AppColors p, String tone, int level) {
  if (level <= 0) return heatEmpty(p);
  final List<Color> ramp = heatRamp(p, tone);
  return ramp[(level - 1).clamp(0, ramp.length - 1)];
}
