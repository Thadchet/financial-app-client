import 'package:flutter/material.dart';

/// Design tokens mirrored from personal-finance-app.pen (variables panel).
/// Keep names in sync with the design file.
abstract final class AppColors {
  static const bg = Color(0xFFF4F5F7);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF14171C);
  static const muted = Color(0xFF6B7280);
  static const line = Color(0xFFE6E8EC);
  static const accent = Color(0xFF16725E);
  static const accentSoft = Color(0xFFE3F1EC);
  static const expense = Color(0xFFC2410C);
  static const expenseSoft = Color(0xFFFBEDE5);

  /// Budget "ใกล้เต็ม" / ahead of pace (B1, B3).
  static const warn = Color(0xFFD08A0A);
  static const warnSoft = Color(0xFFFDF1DE);
  static const warnInk = Color(0xFF8A5A00);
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
