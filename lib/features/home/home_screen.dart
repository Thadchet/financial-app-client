import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/clock.dart';
import '../../core/date_th.dart';
import '../../core/money.dart';
import '../../core/period.dart';
import '../../router/router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets/transaction_tile.dart';
import '../settings/settings_providers.dart';
import '../transactions/transaction_repository.dart';

/// Design frame: 01 หน้าหลัก
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cycle = ref.watch(currentCycleProvider);
    final startDay = ref.watch(cycleStartDayProvider).value ?? minCycleStartDay;
    final name = ref.watch(displayNameProvider).value;
    final totals = cycle == null
        ? CycleTotals.zero
        : ref.watch(cycleTotalsProvider(cycle)).value ?? CycleTotals.zero;
    final now = ref.watch(clockProvider)();
    // Room for the floating tab bar (extendBody).
    final bottomInset = MediaQuery.paddingOf(context).bottom + 96;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 8, 20, bottomInset),
          children: [
            _Header(
              greeting: name == null ? 'สวัสดี' : 'สวัสดี, $name',
              title: cycle == null ? '' : cycleLabelTh(cycle, startDay),
            ),
            const SizedBox(height: 24),
            _BalanceCard(totals: totals),
            const SizedBox(height: 24),
            if (cycle != null)
              _SpendingHint(totals: totals, daysLeft: cycle.daysLeft(now)),
            const SizedBox(height: 24),
            const _Modules(),
            const SizedBox(height: 24),
            _Recent(now: now),
          ],
        ),
      ),
    );
  }
}

/// "ธันวาคม 2569" for calendar-month cycles, "25 พ.ย. – 24 ธ.ค." otherwise.
String cycleLabelTh(Cycle cycle, int startDay) {
  if (startDay == 1) return monthYearTh(cycle.start);
  final last = cycle.endExclusive.subtract(const Duration(days: 1));
  return '${cycle.start.day} ${monthShortTh(cycle.start)} – '
      '${last.day} ${monthShortTh(last)}';
}

class _Header extends StatelessWidget {
  const _Header({required this.greeting, required this.title});

  final String greeting;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                style: const TextStyle(fontSize: 15, color: AppColors.muted),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        Material(
          color: AppColors.surface,
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: 'การแจ้งเตือน',
            icon: const Icon(LucideIcons.bell, size: 20, color: AppColors.ink),
            onPressed: () =>
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('เร็วๆ นี้'))),
          ),
        ),
      ],
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.totals});

  final CycleTotals totals;

  static const _dim = Color(0xB3FFFFFF);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'คงเหลือเดือนนี้',
            style: TextStyle(fontSize: 14, color: _dim),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatThb(totals.net),
              key: const Key('net'),
              style: const TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.5,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _InOut(
                  icon: LucideIcons.arrowDownLeft,
                  label: 'รายรับ',
                  amount: totals.income,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _InOut(
                  icon: LucideIcons.arrowUpRight,
                  label: 'รายจ่าย',
                  amount: totals.expense,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InOut extends StatelessWidget {
  const _InOut({required this.icon, required this.label, required this.amount});

  final IconData icon;
  final String label;
  final Satang amount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: AppColors.accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: _BalanceCard._dim,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatThb(amount, compact: true),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SpendingHint extends StatelessWidget {
  const _SpendingHint({required this.totals, required this.daysLeft});

  final CycleTotals totals;
  final int daysLeft;

  @override
  Widget build(BuildContext context) {
    final ratio = totals.spentRatio;
    final over = ratio != null && ratio > 1;
    final label = switch (ratio) {
      null when totals.expense.value > 0 => 'ยังไม่มีรายรับในรอบนี้',
      null => 'ยังไม่มีรายการในรอบนี้',
      _ => 'ใช้ไปแล้ว ${(ratio * 100).round()}% ของรายรับ',
    };

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  color: over ? AppColors.expense : AppColors.muted,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'เหลือ $daysLeft วัน',
              style: const TextStyle(fontSize: 14, color: AppColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (ratio ?? (totals.expense.value > 0 ? 1 : 0))
                .clamp(0, 1)
                .toDouble(),
            minHeight: 8,
            backgroundColor: AppColors.line,
            color: over || (ratio == null && totals.expense.value > 0)
                ? AppColors.expense
                : AppColors.ink,
          ),
        ),
      ],
    );
  }
}

class _Modules extends StatelessWidget {
  const _Modules();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                'เครื่องมือการเงิน',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
            ),
            SizedBox(width: 8),
            Text(
              'เร็วๆ นี้',
              style: TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _Module(
              icon: LucideIcons.wallet,
              label: 'รายรับ-จ่าย',
              enabled: true,
              onTap: () => context.go(Routes.transactions),
            ),
            const SizedBox(width: 10),
            _Module(
              icon: LucideIcons.target,
              label: 'งบประมาณ',
              enabled: true,
              onTap: () => context.push(Routes.budgets),
            ),
            const SizedBox(width: 10),
            const _Module(icon: LucideIcons.piggyBank, label: 'เงินออม'),
            const SizedBox(width: 10),
            const _Module(icon: LucideIcons.trendingUp, label: 'ลงทุน'),
          ],
        ),
      ],
    );
  }
}

class _Module extends StatelessWidget {
  const _Module({
    required this.icon,
    required this.label,
    this.enabled = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Semantics(
          button: enabled,
          enabled: enabled,
          label: enabled ? label : '$label (เร็วๆ นี้)',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: enabled ? onTap : null,
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: enabled ? AppColors.accentSoft : AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: enabled ? null : Border.all(color: AppColors.line),
                  ),
                  child: Icon(
                    icon,
                    size: 22,
                    color: enabled ? AppColors.accent : AppColors.muted,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: enabled ? AppColors.ink : AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Recent extends ConsumerWidget {
  const _Recent({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(recentTransactionsProvider).value ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(
                child: Text(
                  'รายการล่าสุด',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
              ),
              if (items.isNotEmpty)
                GestureDetector(
                  onTap: () => context.go(Routes.transactions),
                  child: const Text(
                    'ดูทั้งหมด',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.accent,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.list),
          ),
          child: items.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Text(
                    'ยังไม่มีรายการ\nกด + เพื่อจดรายการแรก',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: AppColors.muted,
                      height: 1.5,
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (final item in items)
                      TransactionTile(
                        item: item,
                        now: now,
                        onTap: () =>
                            context.push(Routes.editTransaction(item.tx.id)),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
