import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../db/database.dart';
import '../../ui/icons.dart';
import '../../ui/tokens.dart';
import 'budget_progress.dart';

Color levelColor(BudgetLevel l) => switch (l) {
  BudgetLevel.ok => AppColors.accent,
  BudgetLevel.near => AppColors.warn,
  BudgetLevel.over => AppColors.expense,
};

/// Category icon on its pale box; the wallet icon for the overall budget.
class BudgetIconBox extends StatelessWidget {
  const BudgetIconBox({
    super.key,
    required this.icon,
    required this.color,
    this.size = 40,
  });

  factory BudgetIconBox.of(CategoryRow? c, {double size = 40}) => BudgetIconBox(
    icon: c == null ? LucideIcons.wallet : iconFor(c.icon),
    color: c == null ? AppColors.accent : userColor(c.color),
    size: size,
  );

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: softOf(color),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, size: size / 2, color: color),
    );
  }
}

/// Progress track; [marker] (0–1) draws the even-pace line for today.
class BudgetBar extends StatelessWidget {
  const BudgetBar({
    super.key,
    required this.ratio,
    required this.color,
    this.height = 6,
    this.marker,
  });

  final double ratio;
  final Color color;
  final double height;
  final double? marker;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        return SizedBox(
          height: height + (marker == null ? 0 : 8),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: height,
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(height),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  height: height,
                  width: w * ratio.clamp(0.0, 1.0),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(height),
                  ),
                ),
              ),
              if (marker case final m?)
                Positioned(
                  left: (w * m.clamp(0.0, 1.0) - 1).clamp(0.0, w - 2),
                  top: 0,
                  bottom: 0,
                  child: Container(width: 2, color: AppColors.ink),
                ),
            ],
          ),
        );
      },
    );
  }
}

class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.filled = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? AppColors.accentFill : AppColors.surface,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(
          icon,
          size: 20,
          color: filled ? Colors.white : AppColors.ink,
        ),
        onPressed: onPressed,
      ),
    );
  }
}
