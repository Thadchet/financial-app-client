import 'package:flutter/material.dart';

import 'tokens.dart';

/// Bundled in assets/fonts (400/500/600), so text renders the same offline.
/// w700 has no file and falls back to the nearest weight (600).
const appFontFamily = 'IBM Plex Sans Thai';

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.accent,
      primary: AppColors.accent,
      surface: AppColors.surface,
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
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    dividerColor: AppColors.line,
  );
}
