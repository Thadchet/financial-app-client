import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/clock.dart';
import '../../core/date_th.dart';
import '../../core/money.dart';
import '../../core/period.dart';
import '../../db/database.dart';
import '../../router/router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets/transaction_tile.dart';
import '../reports/report_period.dart';
import '../settings/settings_providers.dart';
import 'transaction_repository.dart';
import '../../l10n/strings.dart';

/// Tab "รายการ": every transaction of one budget month, grouped by day.
/// No frame in the design file — built from the same tokens and the
/// "Transaction Row" component.
class TransactionsScreen extends ConsumerWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(transactionListFilterProvider);
    final ctrl = ref.read(transactionListFilterProvider.notifier);
    final period = ref.watch(transactionListPeriodProvider);
    final now = ref.watch(clockProvider)();
    final isCurrent = period.contains(now);
    final async = ref.watch(transactionListProvider);
    final items = async.value ?? const [];
    final groups = groupByDay(items);
    final income = items
        .where((i) => i.tx.kind == EntryKind.income)
        .fold(0, (s, i) => s + i.tx.amount);
    final expense = items
        .where((i) => i.tx.kind == EntryKind.expense)
        .fold(0, (s, i) => s + i.tx.amount);
    final bottomInset = MediaQuery.paddingOf(context).bottom + 96;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              sliver: SliverList.list(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr.tabTransactions,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      _PeriodStepper(
                        label: period.label,
                        onPrev: ctrl.previousMonth,
                        onNext: isCurrent ? null : ctrl.nextMonth,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _KindChips(kind: filter.kind, onChanged: ctrl.setKind),
                  const SizedBox(height: 12),
                  _Totals(
                    income: filter.kind == EntryKind.expense
                        ? null
                        : Satang(income),
                    expense: filter.kind == EntryKind.income
                        ? null
                        : Satang(expense),
                    count: items.length,
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            if (async.hasValue && groups.isEmpty)
              const SliverFillRemaining(hasScrollBody: false, child: _Empty())
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, bottomInset),
                sliver: SliverList.builder(
                  itemCount: groups.length,
                  itemBuilder: (context, i) =>
                      _DaySection(group: groups[i], now: now),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// State

class TransactionListFilter {
  const TransactionListFilter({required this.anchor, this.kind});

  /// Any date inside the shown budget month.
  final DateTime anchor;

  /// Null = both kinds.
  final EntryKind? kind;
}

class TransactionListFilterController extends Notifier<TransactionListFilter> {
  @override
  TransactionListFilter build() =>
      TransactionListFilter(anchor: ref.read(clockProvider)());

  void setKind(EntryKind? kind) =>
      state = TransactionListFilter(anchor: state.anchor, kind: kind);

  // Computed here rather than via transactionListPeriodProvider, which
  // depends on this notifier (reading it would be circular).
  ReportPeriod get _period => ReportPeriod.containing(
    ReportKind.month,
    state.anchor,
    ref.read(cycleStartDayProvider).value ?? minCycleStartDay,
  );

  void previousMonth() => _move(_period.previous.start);

  void nextMonth() => _move(_period.endExclusive);

  void _move(DateTime anchor) =>
      state = TransactionListFilter(anchor: anchor, kind: state.kind);
}

final transactionListFilterProvider =
    NotifierProvider<TransactionListFilterController, TransactionListFilter>(
      TransactionListFilterController.new,
    );

final transactionListPeriodProvider = Provider<ReportPeriod>((ref) {
  final anchor = ref.watch(
    transactionListFilterProvider.select((f) => f.anchor),
  );
  final startDay = ref.watch(cycleStartDayProvider).value ?? minCycleStartDay;
  return ReportPeriod.containing(ReportKind.month, anchor, startDay);
});

final transactionListProvider =
    StreamProvider.autoDispose<List<TransactionWithCategory>>((ref) {
      final period = ref.watch(transactionListPeriodProvider);
      final kind = ref.watch(
        transactionListFilterProvider.select((f) => f.kind),
      );
      return ref
          .watch(transactionRepositoryProvider)
          .watchInRange(period.range, kind: kind);
    });

// ---------------------------------------------------------------------------
// Widgets

class _PeriodStepper extends StatelessWidget {
  const _PeriodStepper({
    required this.label,
    required this.onPrev,
    required this.onNext,
  });

  final String label;
  final VoidCallback onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    Widget arrow(IconData icon, String tip, VoidCallback? onTap) => IconButton(
      tooltip: tip,
      visualDensity: VisualDensity.compact,
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      color: AppColors.ink,
      disabledColor: AppColors.line,
    );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          arrow(LucideIcons.chevronLeft, tr.prevMonth, onPrev),
          Text(
            label,
            key: const Key('list-period'),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
          arrow(LucideIcons.chevronRight, tr.nextMonth, onNext),
        ],
      ),
    );
  }
}

class _KindChips extends StatelessWidget {
  const _KindChips({required this.kind, required this.onChanged});

  final EntryKind? kind;
  final ValueChanged<EntryKind?> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget chip(EntryKind? k, String label) {
      final selected = k == kind;
      final fg = switch (k) {
        EntryKind.expense => AppColors.expense,
        EntryKind.income => AppColors.accent,
        null => AppColors.ink,
      };
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Semantics(
          button: true,
          selected: selected,
          child: Material(
            color: selected ? AppColors.surface : Colors.transparent,
            shape: StadiumBorder(
              side: BorderSide(color: selected ? fg : AppColors.line),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => onChanged(k),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? fg : AppColors.muted,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip(null, tr.all),
          chip(EntryKind.expense, tr.expense),
          chip(EntryKind.income, tr.income),
        ],
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({
    required this.income,
    required this.expense,
    required this.count,
  });

  final Satang? income;
  final Satang? expense;
  final int count;

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(fontSize: 14, color: AppColors.muted);
    return Row(
      children: [
        Expanded(
          child: Text(
            tr.txCount(count),
            style: muted,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (income != null)
                  Text(
                    tr.inAmount(formatThb(income!, compact: true)),
                    key: const Key('list-income'),
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.accent,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                if (income != null && expense != null)
                  const SizedBox(width: 12),
                if (expense != null)
                  Text(
                    tr.outAmount(formatThb(expense!, compact: true)),
                    key: const Key('list-expense'),
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.expense,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DaySection extends StatelessWidget {
  const _DaySection({required this.group, required this.now});

  final DayGroup group;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final net = group.net;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    dayHeaderTh(group.day, now: now),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  formatSignedThb(
                    Satang(net.value.abs()),
                    isExpense: net.isNegative,
                  ),
                  style: const TextStyle(fontSize: 14, color: AppColors.muted),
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
            child: Column(
              children: [
                for (final item in group.items)
                  TransactionTile(
                    item: item,
                    now: now,
                    meta: [
                      item.category.name,
                      if (item.account != null) item.account!.name,
                    ].join(' · '),
                    onTap: () =>
                        context.push(Routes.editTransaction(item.tx.id)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 120),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(LucideIcons.receiptText, size: 40, color: AppColors.line),
          SizedBox(height: 12),
          Text(
            tr.noTxThisMonth,
            style: TextStyle(fontSize: 15, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
