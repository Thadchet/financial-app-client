import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'tokens.dart';

/// Maps Lucide icon names stored in the DB (categories, accounts) to glyphs.
/// Add an entry here when a new icon becomes selectable.
const _byName = <String, IconData>{
  'utensils': LucideIcons.utensils,
  'train-front': LucideIcons.trainFront,
  'shopping-bag': LucideIcons.shoppingBag,
  'receipt': LucideIcons.receipt,
  'clapperboard': LucideIcons.clapperboard,
  'heart-pulse': LucideIcons.heartPulse,
  'coffee': LucideIcons.coffee,
  'wallet': LucideIcons.wallet,
  'gift': LucideIcons.gift,
  'coins': LucideIcons.coins,
  'banknote': LucideIcons.banknote,
  'smartphone': LucideIcons.smartphone,
  'landmark': LucideIcons.landmark,
  'credit-card': LucideIcons.creditCard,
  'cat': LucideIcons.cat,
  'paw-print': LucideIcons.pawPrint,
  'dumbbell': LucideIcons.dumbbell,
  'book-open': LucideIcons.bookOpen,
  'graduation-cap': LucideIcons.graduationCap,
  'plane': LucideIcons.plane,
  'baby': LucideIcons.baby,
  'house': LucideIcons.house,
  'car': LucideIcons.car,
  'fuel': LucideIcons.fuel,
  'bus': LucideIcons.bus,
  'shirt': LucideIcons.shirt,
  'scissors': LucideIcons.scissors,
  'pill': LucideIcons.pill,
  'pizza': LucideIcons.pizza,
  'beer': LucideIcons.beer,
  'gamepad-2': LucideIcons.gamepad2,
  'music': LucideIcons.music,
  'wifi': LucideIcons.wifi,
  'zap': LucideIcons.zap,
  'droplet': LucideIcons.droplet,
  'wrench': LucideIcons.wrench,
  'sparkles': LucideIcons.sparkles,
  'piggy-bank': LucideIcons.piggyBank,
  'briefcase': LucideIcons.briefcase,
  'trending-up': LucideIcons.trendingUp,
  'hand-coins': LucideIcons.handCoins,
  'tag': LucideIcons.tag,
};

IconData iconFor(String name) => _byName[name] ?? LucideIcons.circle;

/// Icons offered when creating or editing a category, in picker order.
/// The first six are the ones shown in design frame 03.
const categoryIconChoices = [
  'cat', 'dumbbell', 'book-open', 'gift', 'plane', 'baby', //
  'utensils', 'coffee', 'pizza', 'beer', 'shopping-bag', 'shirt',
  'train-front', 'bus', 'car', 'fuel', 'house', 'receipt',
  'wifi', 'zap', 'droplet', 'smartphone', 'heart-pulse', 'pill',
  'clapperboard',
  'gamepad-2',
  'music',
  'graduation-cap',
  'paw-print',
  'scissors',
  'wrench', 'sparkles', 'wallet', 'coins', 'hand-coins', 'piggy-bank',
  'briefcase', 'trending-up', 'banknote', 'tag',
];

/// Colors offered for categories (design frame 03, plus the health red).
const categoryColorChoices = [
  0xFF16725E,
  0xFF1D4ED8,
  0xFFC2410C,
  0xFFBE185D,
  0xFF6D28D9,
  0xFF7C5E10,
  0xFFB91C1C,
  0xFF14171C,
];

/// A category or account color as shown on screen. Users pick colors for a
/// white background, so in dark mode dark ones are lightened, keeping their
/// hue, until they read on the card.
Color userColor(int argb) {
  final color = Color(argb);
  if (!AppColors.isDark) return color;
  final card = AppColors.surface.computeLuminance() + 0.05;
  var hsl = HSLColor.fromColor(color);
  while ((hsl.toColor().computeLuminance() + 0.05) / card < 4.5 &&
      hsl.lightness < 1) {
    hsl = hsl.withLightness((hsl.lightness + 0.02).clamp(0.0, 1.0));
  }
  return hsl.toColor();
}

/// Soft background behind an icon drawn in [color] (design's "Icon Box").
Color softOf(Color color) => Color.alphaBlend(
  color.withValues(alpha: AppColors.isDark ? 0.16 : 0.1),
  AppColors.surface,
);
