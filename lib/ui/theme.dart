import 'package:flutter/material.dart';

import 'tokens.dart';

/// Bundled in assets/fonts (400/700), so text renders the same offline.
/// The font ships only these two weights: w500 renders as Regular and
/// w600 as Bold (Flutter picks the nearest file).
const appFontFamily = 'LINE Seed Sans TH';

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
