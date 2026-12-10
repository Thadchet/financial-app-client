import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../ui/tokens.dart';
import 'router.dart';
import '../l10n/strings.dart';

/// Bottom tab bar from the design: 4 tabs + a raised center "add" button.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static List<(IconData, String)> get _tabs => [
    (LucideIcons.house, tr.tabHome),
    (LucideIcons.receiptText, tr.tabTransactions),
    (LucideIcons.chartPie, tr.tabReports),
    (LucideIcons.layoutGrid, tr.tabMore),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      extendBody: true,
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(AppRadius.tabBar),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              _tab(0),
              _tab(1),
              Expanded(child: Center(child: _AddButton())),
              _tab(2),
              _tab(3),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tab(int index) {
    final (icon, label) = _tabs[index];
    final selected = shell.currentIndex == index;
    final color = selected ? AppColors.accent : AppColors.muted;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onTap: () => shell.goBranch(index, initialLocation: selected),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 11, color: color)),
          ],
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.accentFill,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => context.push(Routes.addTransaction),
        child: const SizedBox(
          width: 48,
          height: 48,
          child: Icon(LucideIcons.plus, color: Colors.white, size: 24),
        ),
      ),
    );
  }
}
