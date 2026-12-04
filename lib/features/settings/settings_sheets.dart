import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/period.dart';
import '../../ui/tokens.dart';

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
              const Text(
                'สกุลเงินหลัก',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('฿ บาทไทย (THB)'),
                trailing: const Icon(
                  LucideIcons.check,
                  color: AppColors.accent,
                ),
                onTap: () => Navigator.of(context).pop(),
              ),
              const Text(
                'ตอนนี้รองรับเงินบาทเท่านั้น',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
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
            const Text(
              'วันเริ่มรอบเดือน',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            const Text(
              'เช่น เงินเดือนออกวันที่ 25 เลือก 25 แล้วรอบจะนับวันที่ 25 ถึง 24 ของเดือนถัดไป',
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
                    color: d == selected ? AppColors.accent : AppColors.bg,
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
