// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

/// Typographic helpers mirroring the web app's Tailwind classes:
/// `font-black uppercase tracking-tighter`, `text-[10px] font-bold tracking-widest`, ...
class T {
  const T._();

  static const String family = 'PlusJakarta';

  static TextStyle _base(
    double size,
    FontWeight weight,
    Color color, {
    double spacing = 0,
    double height = 1.2,
    FontStyle style = FontStyle.normal,
  }) {
    return TextStyle(
      fontFamily: family,
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: spacing,
      height: height,
      fontStyle: style,
    );
  }

  /// Plus Jakarta Sans ships 400–800 in this app; asking for 900 makes the
  /// renderer fake-bold the 800 face, which closes counters and makes small
  /// text look glued together. Small headings stay at 700, large ones at 800.
  static FontWeight _weightFor(double size) =>
      size <= 14 ? FontWeight.w700 : FontWeight.w800;

  /// Big display headings (`font-black tracking-tighter`).
  static TextStyle display(double size, Color color, {double spacing = -0.6}) =>
      _base(size, FontWeight.w800, color, spacing: spacing, height: 1.05);

  /// Section and card headings. No negative tracking: at 13 px the old −0.5 px
  /// made adjacent letters touch once the weight was heavy.
  static TextStyle title(double size, Color color, {double spacing = 0}) =>
      _base(size, _weightFor(size), color, spacing: spacing, height: 1.22);

  /// Micro labels (`text-[10px] font-black uppercase tracking-[0.2em]`).
  static TextStyle label(
    double size,
    Color color, {
    double spacing = 1.5,
    FontWeight weight = FontWeight.w700,
  }) =>
      _base(size, weight, color, spacing: spacing, height: 1.15);

  /// Standard copy.
  static TextStyle body(
    double size,
    Color color, {
    FontWeight weight = FontWeight.w500,
    double height = 1.45,
    double spacing = 0,
  }) =>
      _base(size, weight, color, height: height, spacing: spacing);

  /// Numeric readouts (`font-black tabular`).
  static TextStyle number(double size, Color color, {double spacing = -0.2}) =>
      _base(size, _weightFor(size), color, spacing: spacing, height: 1.05);

  /// Quotes / hints (`font-medium italic`).
  static TextStyle quote(double size, Color color, {double height = 1.5}) =>
      _base(size, FontWeight.w500, color, height: height, style: FontStyle.italic);
}

/// Reusable blur/soft shadow used by glass surfaces.
const List<BoxShadow> softShadow = <BoxShadow>[
  BoxShadow(color: Color(0x0A000000), blurRadius: 28, offset: Offset(0, 12)),
];

const List<BoxShadow> liftedShadow = <BoxShadow>[
  BoxShadow(color: Color(0x1F000000), blurRadius: 40, offset: Offset(0, 18)),
];
