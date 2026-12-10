import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/period.dart';
import '../../ui/tokens.dart';
import '../../l10n/strings.dart';

/// Max length of the display name (A3 / A4).
const maxDisplayName = 30;

/// Cycle start day picker shared by A3 and A4. Null when dismissed.
Future<int?> showCycleDaySheet(BuildContext context, {required int selected}) =>
    showModalBottomSheet<int>(
      context: context,
      useRootNavigator: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      builder: (_) => _CycleDaySheet(selected: selected),
    );

/// Only THB for now; the sheet explains that.
Future<void> showCurrencySheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr.mainCurrency,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr.thbName),
                trailing: Icon(LucideIcons.check, color: AppColors.accent),
                onTap: () => Navigator.of(context).pop(),
              ),
              Text(
                tr.onlyThb,
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );

/// Thai / English picker. Null when dismissed.
Future<AppLanguage?> showLanguageSheet(
  BuildContext context, {
  required AppLanguage selected,
}) => showModalBottomSheet<AppLanguage>(
  context: context,
  useRootNavigator: true,
  backgroundColor: AppColors.surface,
  showDragHandle: true,
  builder: (context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr.languageLabel,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          for (final (lang, name) in [
            (AppLanguage.th, tr.languageThai),
            (AppLanguage.en, tr.languageEnglish),
          ])
            ListTile(
              key: Key('language-${lang.code}'),
              contentPadding: EdgeInsets.zero,
              title: Text(name),
              trailing: lang == selected
                  ? Icon(LucideIcons.check, color: AppColors.accent)
                  : null,
              onTap: () => Navigator.of(context).pop(lang),
            ),
        ],
      ),
    ),
  ),
);

Future<ThemeMode?> showThemeSheet(
  BuildContext context, {
  required ThemeMode selected,
}) => showModalBottomSheet<ThemeMode>(
  context: context,
  useRootNavigator: true,
  backgroundColor: AppColors.surface,
  showDragHandle: true,
  builder: (context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr.themeLabel,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          for (final (mode, icon) in const [
            (ThemeMode.system, LucideIcons.smartphone),
            (ThemeMode.light, LucideIcons.sun),
            (ThemeMode.dark, LucideIcons.moon),
          ])
            ListTile(
              key: Key('theme-${mode.name}'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(icon, size: 20, color: AppColors.ink),
              title: Text(tr.themeName(mode)),
              trailing: mode == selected
                  ? Icon(LucideIcons.check, color: AppColors.accent)
                  : null,
              onTap: () => Navigator.of(context).pop(mode),
            ),
        ],
      ),
    ),
  ),
);

class _CycleDaySheet extends StatelessWidget {
  const _CycleDaySheet({required this.selected});

  final int selected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr.cycleStartDay,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              tr.cycleDayHelp,
              style: TextStyle(fontSize: 14, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (var d = minCycleStartDay; d <= maxCycleStartDay; d++)
                  Material(
                    color: d == selected ? AppColors.accentFill : AppColors.bg,
                    shape: const CircleBorder(),
                    child: InkWell(
                      key: Key('cycle-day-$d'),
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.of(context).pop(d),
                      child: Center(
                        child: Text(
                          '$d',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: d == selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: d == selected ? Colors.white : AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
