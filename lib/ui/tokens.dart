import 'package:flutter/material.dart';

/// One set of colors. Names mirror personal-finance-app.pen (variables
/// panel); the light values are the design's, the dark ones are ours.
final class AppPalette {
  const AppPalette._({
    required this.brightness,
    required this.bg,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.line,
    required this.chevron,
    required this.thumb,
    required this.accent,
    required this.accentFill,
    required this.accentSoft,
    required this.expense,
    required this.expenseSoft,
    required this.warn,
    required this.warnSoft,
    required this.warnInk,
  });

  static const light = AppPalette._(
    brightness: Brightness.light,
    bg: Color(0xFFF4F5F7),
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF14171C),
    muted: Color(0xFF6B7280),
    line: Color(0xFFE6E8EC),
    chevron: Color(0xFFB6BBC4),
    thumb: Color(0xFFFFFFFF),
    accent: Color(0xFF16725E),
    accentFill: Color(0xFF16725E),
    accentSoft: Color(0xFFE3F1EC),
    expense: Color(0xFFC2410C),
    expenseSoft: Color(0xFFFBEDE5),
    warn: Color(0xFFD08A0A),
    warnSoft: Color(0xFFFDF1DE),
    warnInk: Color(0xFF8A5A00),
  );

  static const dark = AppPalette._(
    brightness: Brightness.dark,
    bg: Color(0xFF0F1215),
    surface: Color(0xFF1A1E23),
    ink: Color(0xFFF1F3F5),
    muted: Color(0xFF9AA3AF),
    line: Color(0xFF2E343B),
    chevron: Color(0xFF5F6773),
    thumb: Color(0xFF3D444D),
    accent: Color(0xFF4DC2A3),
    accentFill: Color(0xFF17806A),
    accentSoft: Color(0xFF16322B),
    expense: Color(0xFFF58A5B),
    expenseSoft: Color(0xFF3A2218),
    warn: Color(0xFFE5A93B),
    warnSoft: Color(0xFF36290F),
    warnInk: Color(0xFFF0C36A),
  );

  static AppPalette of(Brightness b) => b == Brightness.dark ? dark : light;

  final Brightness brightness;
  final Color bg,
      surface,
      ink,
      muted,
      line,
      chevron,
      thumb,
      accent,
      accentFill,
      accentSoft,
      expense,
      expenseSoft,
      warn,
      warnSoft,
      warnInk;
}

/// Colors of the active theme. Like `tr`, these are read from a global that
/// WalletApp sets before rebuilding the whole tree, so never cache one in a
/// const, a static final or a State field.
abstract final class AppColors {
  static AppPalette current = AppPalette.light;
  static bool get isDark => current.brightness == Brightness.dark;

  static Color get bg => current.bg;
  static Color get surface => current.surface;
  static Color get ink => current.ink;
  static Color get muted => current.muted;
  static Color get line => current.line;
  static Color get chevron => current.chevron;

  /// Selected segment of a toggle, on a [line] track.
  static Color get thumb => current.thumb;

  /// Accent for text, icons and thin marks.
  static Color get accent => current.accent;

  /// Accent behind white text or icons: buttons, the balance card.
  static Color get accentFill => current.accentFill;
  static Color get accentSoft => current.accentSoft;
  static Color get expense => current.expense;
  static Color get expenseSoft => current.expenseSoft;

  /// Budget "ใกล้เต็ม" / ahead of pace (B1, B3).
  static Color get warn => current.warn;
  static Color get warnSoft => current.warnSoft;
  static Color get warnInk => current.warnInk;
}

abstract final class AppRadius {
  static const card = 20.0;
  static const list = 16.0;
  static const pill = 24.0;
  static const tabBar = 30.0;
}

abstract final class AppSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
}
