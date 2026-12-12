import 'package:flutter/material.dart';

import 'tokens.dart';

/// Bundled in assets/fonts (400/700), so text renders the same offline.
/// The font ships only these two weights: w500 renders as Regular and
/// w600 as Bold (Flutter picks the nearest file).
const appFontFamily = 'LINE Seed Sans TH';

/// Theme for the palette currently in [AppColors].
ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      brightness: AppColors.current.brightness,
      seedColor: AppColors.accent,
      primary: AppColors.accent,
      // On the bright dark-mode accent (e.g. the picked day in the date
      // picker) white is too faint.
      onPrimary: AppColors.isDark ? AppColors.bg : Colors.white,
      surface: AppColors.surface,
      // Dialogs and date pickers: the seeded dark gray is greenish.
      surfaceContainerHigh: AppColors.isDark ? const Color(0xFF252A31) : null,
      error: AppColors.expense,
    ),
    scaffoldBackgroundColor: AppColors.bg,
    fontFamily: appFontFamily,
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    dividerColor: AppColors.line,
    // Filled buttons sit on accentFill, where white reads in both themes.
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.disabled) ? null : Colors.white,
        ),
      ),
    ),
  );
}
