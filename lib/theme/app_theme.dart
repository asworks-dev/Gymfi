// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_text.dart';

ThemeData buildAppTheme(AppColors p) {
  final Brightness brightness = p.isDark ? Brightness.dark : Brightness.light;
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: p.primary,
    brightness: brightness,
  ).copyWith(
    primary: p.primary,
    onPrimary: p.onPrimary,
    secondary: p.secondary,
    surface: p.background,
    onSurface: p.foreground,
    error: p.danger,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: T.family,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.background,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    splashColor: Colors.transparent,
    dividerColor: p.hairline,
    iconTheme: IconThemeData(color: p.slateSecondary),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.foreground,
      contentTextStyle: T.label(10, p.background, spacing: 1.2),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.sheet,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      modalBackgroundColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(40)),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.primary,
      selectionColor: p.primary.withValues(alpha: 0.25),
      selectionHandleColor: p.primary,
    ),
  );
}
