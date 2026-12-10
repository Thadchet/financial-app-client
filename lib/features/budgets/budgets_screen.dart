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
import 'budget_editor_sheet.dart';
import 'budget_progress.dart';
import 'budget_repository.dart';
import 'budget_widgets.dart';
import '../../ui/theme.dart';
import '../../l10n/strings.dart';

/// "1–31 ธ.ค. 2569" or "25 พ.ย. – 24 ธ.ค. 2569".
String cycleRangeTh(Cycle c) {
  final last = c.endExclusive.subtract(const Duration(days: 1));
  if (c.start.month == last.month && c.start.year == last.year) {
    return '${c.start.day}–${dayMonthYearTh(last)}';
  }
  return '${c.start.day} ${monthShortTh(c.start)} – ${dayMonthYearTh(last)}';
}

String _baht(Satang s) => formatThb(s, compact: true);
String _bahtAbs(Satang s) => _baht(Satang(s.value.abs()));

/// Design frame B1 ภาพรวมงบประมาณ.
class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(budgetOverviewProvider);
    final today = ref.watch(clockProvider)();

    return Scaffold(
      body: SafeArea(
        child: overview == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  _Header(cycle: overview.cycle, today: today),
                  const SizedBox(height: 20),
                  if (overview.isEmpty)
                    const _Empty()
                  else ...[
                    _Summary(overview: overview, today: today),
                    ..._alert(context, overview, today),
                    const SizedBox(height: 24),
                    _CategoryList(overview: overview, today: today),
                  ],
                ],
              ),
      ),
    );
  }

  /// The fullest category that is over or nearly at its budget.
  List<Widget> _alert(BuildContext context, BudgetOverview o, DateTime today) {
    for (final l in o.categories) {
      final p = BudgetProgress(
        amount: l.amount,
        spent: l.spent,
        cycle: o.cycle,
        today: today,
      );
      if (p.level == BudgetLevel.ok) continue;
      final over = p.level == BudgetLevel.over;
      final name = l.category!.name;
      return [
        const SizedBox(height: 16),
        _Alert(
          color: over ? AppColors.expense : AppColors.warnInk,
          background: over ? AppColors.expenseSoft : AppColors.warnSoft,
          title: over
              ? tr.alertOver(name, _bahtAbs(p.available))
              : tr.alertNear(name, (p.ratio * 100).floor()),
          body: over
              ? tr.alertOverBody
              : tr.leftForDays(_baht(p.available), p.daysLeft),
          onAdjust: () => showBudgetEditor(context, existing: l),
        ),
      ];
    }
    return const [];
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.cycle, required this.today});

  final Cycle cycle;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleIconButton(
          icon: LucideIcons.chevronLeft,
          tooltip: tr.back,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr.budgets,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
              ),
              Text(
                '${cycleRangeTh(cycle)} · ${tr.daysLeft(cycle.daysLeft(today))}',
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ],
          ),
        ),
        CircleIconButton(
          icon: LucideIcons.plus,
          tooltip: tr.setBudget,
          filled: true,
          onPressed: () => showBudgetEditor(context),
        ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        children: [
          const BudgetIconBox(
            icon: LucideIcons.target,
            color: AppColors.accent,
            size: 56,
          ),
          const SizedBox(height: 16),
          Text(
            tr.noBudgetsYet,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            tr.noBudgetsBody,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: AppColors.muted, height: 1.5),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              onPressed: () => showBudgetEditor(context),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontFamily: appFontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Text(tr.setFirstBudget),
            ),
          ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.overview, required this.today});

  final BudgetOverview overview;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final h = overview.headline;
    final p = BudgetProgress(
      amount: h.amount,
      spent: h.spent,
      cycle: overview.cycle,
      today: today,
    );
    final over = p.level == BudgetLevel.over;
    final total = overview.total;
    const small = TextStyle(fontSize: 13, color: AppColors.muted);

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        key: const Key('budget-summary'),
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: total == null
            ? null
            : () => context.push(Routes.budget(total.id)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          over ? tr.overBudget : tr.canStillSpend,
                          style: small,
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            _bahtAbs(p.available),
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w600,
                              color: over ? AppColors.expense : AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.bottomRight,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            total == null
                                ? tr.sumOfBudgets(_baht(h.amount))
                                : tr.ofBudget(_baht(h.amount)),
                            style: small,
                          ),
                          Text(
                            tr.usedPct((p.ratio * 100).round()),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              BudgetBar(
                ratio: p.ratio,
                color: levelColor(p.level),
                height: 12,
                marker: p.elapsed,
              ),
              if (p.aheadOfPace) ...[
                const SizedBox(height: 6),
                Text(
                  tr.aheadOfPace((p.elapsed * 100).round()),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.warn,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  _Stat(label: tr.perDay, value: _baht(p.dailySafe)),
                  _Stat(
                    label: tr.monthEndForecast,
                    value: _baht(p.forecast),
                    color: p.forecast.value > h.amount.value
                        ? AppColors.expense
                        : null,
                  ),
                  _Stat(label: tr.spentSoFar, value: _baht(h.spent)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: AppColors.muted),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: color ?? AppColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Alert extends StatelessWidget {
  const _Alert({
    required this.color,
    required this.background,
    required this.title,
    required this.body,
    required this.onAdjust,
  });

  final Color color;
  final Color background;
  final String title;
  final String body;
  final VoidCallback onAdjust;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.triangleAlert, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                Text(body, style: TextStyle(fontSize: 12, color: color)),
              ],
            ),
          ),
          TextButton(
            onPressed: onAdjust,
            style: TextButton.styleFrom(foregroundColor: color),
            child: Text(
              tr.adjust,
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryList extends StatelessWidget {
  const _CategoryList({required this.overview, required this.today});

  final BudgetOverview overview;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final lines = overview.categories;
    final unbudgeted = overview.unbudgeted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                tr.budgetsByCategory,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
            ),
            SizedBox(width: 8),
            Text(
              tr.sortedByUsed,
              style: TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (lines.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.list),
            ),
            child: Column(
              children: [
                for (final l in lines)
                  _LineRow(line: l, cycle: overview.cycle, today: today),
              ],
            ),
          ),
        if (lines.isEmpty || unbudgeted.value > 0) ...[
          const SizedBox(height: 12),
          _Unbudgeted(spent: unbudgeted),
        ],
      ],
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({
    required this.line,
    required this.cycle,
    required this.today,
  });

  final BudgetLine line;
  final Cycle cycle;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final p = BudgetProgress(
      amount: line.amount,
      spent: line.spent,
      cycle: cycle,
      today: today,
    );
    final over = p.level == BudgetLevel.over;
    return InkWell(
      onTap: () => context.push(Routes.budget(line.id)),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            Row(
              children: [
                BudgetIconBox.of(line.category),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        line.category!.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        over
                            ? tr.overBy(_bahtAbs(p.available))
                            : tr.amountLeft(_baht(p.available)),
                        style: TextStyle(
                          fontSize: 12,
                          color: over ? AppColors.expense : AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _baht(line.spent),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '/ ${_baht(line.amount)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            BudgetBar(ratio: p.ratio, color: levelColor(p.level)),
          ],
        ),
      ),
    );
  }
}

class _Unbudgeted extends StatelessWidget {
  const _Unbudgeted({required this.spent});

  final Satang spent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          const Icon(
            LucideIcons.circleDashed,
            size: 18,
            color: AppColors.muted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              spent.value > 0
                  ? tr.unbudgetedSpent(_baht(spent))
                  : tr.noCategoryBudgets,
              style: const TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ),
          TextButton(
            onPressed: () => showBudgetEditor(context),
            style: TextButton.styleFrom(foregroundColor: AppColors.accent),
            child: Text(
              tr.setBudget,
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
