// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

/// Colour tokens lifted from the GymFi web app (`src/index.css`) and the
/// Tailwind palette used across `App.tsx`.
@immutable
class AppColors {
  const AppColors({
    required this.isDark,
    required this.primary,
    required this.primaryHover,
    required this.onPrimary,
    required this.secondary,
    required this.background,
    required this.foreground,
    required this.card,
    required this.cardStrong,
    required this.subCard,
    required this.sheet,
    required this.field,
    required this.border,
    required this.hairline,
    required this.slateSecondary,
    required this.slateMuted,
    required this.chartBlue,
    required this.chartOrange,
    required this.chartGreen,
    required this.danger,
    required this.overlay,
  });

  final bool isDark;
  final Color primary;
  final Color primaryHover;
  final Color onPrimary;
  final Color secondary;
  final Color background;
  final Color foreground;

  /// Glass surfaces (white/60 in light, black/40 in dark).
  final Color card;

  /// Sheet surface (white/95 in light, #080808 in dark).
  final Color cardStrong;

  /// Solid inset surfaces such as gray-50 / #0F0F0F panels.
  final Color subCard;

  /// Modal sheet fill.
  final Color sheet;

  /// Input fill (white/50 in light, black in dark).
  final Color field;
  final Color border;
  final Color hairline;
  final Color slateSecondary;
  final Color slateMuted;
  final Color chartBlue;
  final Color chartOrange;
  final Color chartGreen;
  final Color danger;

  /// Modal barrier colour.
  final Color overlay;

  static const AppColors light = AppColors(
    isDark: false,
    primary: Color(0xFF6366F1),
    primaryHover: Color(0xFF4F46E5),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF06B6D4),
    background: Color(0xFFFDFDFD),
    foreground: Color(0xFF0F172A),
    card: Color(0x99FFFFFF),
    cardStrong: Color(0xF2FFFFFF),
    subCard: Color(0xFFF9FAFB),
    sheet: Color(0xFFFDFDFD),
    field: Color(0x80FFFFFF),
    border: Color(0x1A0F172A),
    hairline: Color(0x120F172A),
    slateSecondary: Color(0xFF475559),
    slateMuted: Color(0xFF64748B),
    chartBlue: Color(0xFF2563EB),
    chartOrange: Color(0xFFF97316),
    chartGreen: Color(0xFF22C55E),
    danger: Color(0xFFEF4444),
    overlay: Color(0x61000000),
  );

  static const AppColors dark = AppColors(
    isDark: true,
    primary: Color(0xFF22C55E),
    primaryHover: Color(0xFF16A34A),
    onPrimary: Color(0xFF000000),
    secondary: Color(0xFF06B6D4),
    background: Color(0xFF000000),
    foreground: Color(0xFFFFFFFF),
    card: Color(0x66000000),
    cardStrong: Color(0xCC000000),
    subCard: Color(0xFF0F0F0F),
    sheet: Color(0xFF080808),
    field: Color(0xFF000000),
    border: Color(0x24FFFFFF),
    hairline: Color(0x1AFFFFFF),
    slateSecondary: Color(0xFF9CA3AF),
    slateMuted: Color(0xFF94A3B8),
    chartBlue: Color(0xFF2563EB),
    chartOrange: Color(0xFFF97316),
    chartGreen: Color(0xFF22C55E),
    danger: Color(0xFFEF4444),
    overlay: Color(0xB3000000),
  );
}

extension AppPaletteContext on BuildContext {
  AppColors get palette =>
      Theme.of(this).brightness == Brightness.dark ? AppColors.dark : AppColors.light;
}
