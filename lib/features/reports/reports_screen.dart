import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/clock.dart';
import '../../core/money.dart';
import '../../ui/tokens.dart';
import '../transactions/transaction_repository.dart';
import 'insight.dart';
import 'report_controller.dart';
import 'report_period.dart';
import 'report_repository.dart';
import '../../l10n/strings.dart';

/// Design frame: 04 รายงานสรุป
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  // Switching week/month/year swaps every provider for a new family member
  // that starts empty. Keep the last data on screen until the new one lands,
  // so the cards and charts don't drop to zero for a frame and jump back.
  CycleTotals _totals = CycleTotals.zero;
  List<CategorySpend> _byCategory = const [];
  List<TrendPoint> _trend = const [];

  @override
  Widget build(BuildContext context) {
    final period = ref.watch(selectedReportPeriodProvider);
    final isCurrent = ref.watch(isCurrentPeriodProvider(period));
    final totals = _totals =
        ref.watch(cycleTotalsProvider(period.range)).value ?? _totals;
    final byCategory = _byCategory =
        ref.watch(expenseByCategoryProvider(period)).value ?? _byCategory;
    final trend = _trend = ref.watch(trendProvider(period)).value ?? _trend;
    final insight = buildInsight(
      period: period,
      isCurrent: isCurrent,
      current: totals,
      previous: trend.length >= 2 ? trend[trend.length - 2].totals : null,
      top: byCategory.isEmpty ? null : byCategory.first,
    );
    final bottomInset = MediaQuery.paddingOf(context).bottom + 96;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 8, 20, bottomInset),
          children: [
            _Header(period: period),
            const SizedBox(height: 24),
            _KindToggle(
              kind: period.kind,
              onChanged: ref.read(reportControllerProvider.notifier).setKind,
            ),
            const SizedBox(height: 24),
            _Summary(totals: totals),
            const SizedBox(height: 24),
            _Breakdown(slices: topWithOther(byCategory), total: totals.expense),
            const SizedBox(height: 24),
            _Trend(points: trend),
            if (insight != null) ...[
              const SizedBox(height: 24),
              _Insight(text: insight),
            ],
          ],
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.period});

  final ReportPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        Expanded(
          child: Text(
            tr.tabReports,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
          ),
        ),
        Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            key: const Key('period-picker'),
            borderRadius: BorderRadius.circular(20),
            onTap: () async {
              final picked = await _showPeriodPicker(
                context,
                period,
                ref.read(clockProvider)(),
              );
              if (picked != null) {
                ref.read(reportControllerProvider.notifier).select(picked);
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    period.label,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    LucideIcons.chevronDown,
                    size: 16,
                    color: AppColors.ink,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Future<ReportPeriod?> _showPeriodPicker(
  BuildContext context,
  ReportPeriod selected,
  DateTime now,
) {
  final latest = ReportPeriod.containing(
    selected.kind,
    now,
    selected.cycleStartDay,
  );
  final options = latest
      .trailing(selected.kind == ReportKind.year ? 5 : 12)
      .reversed
      .toList();

  return showModalBottomSheet<ReportPeriod>(
    context: context,
    useRootNavigator: true,
    backgroundColor: AppColors.surface,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        children: [
          for (final p in options)
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: Text(p.label),
              trailing: p == selected
                  ? const Icon(
                      LucideIcons.circleCheck,
                      color: AppColors.accent,
                      size: 20,
                    )
                  : null,
              onTap: () => Navigator.of(context).pop(p),
            ),
        ],
      ),
    ),
  );
}

class _KindToggle extends StatelessWidget {
  const _KindToggle({required this.kind, required this.onChanged});

  final ReportKind kind;
  final ValueChanged<ReportKind> onChanged;

  static Map<ReportKind, String> get _labels => {
    ReportKind.week: tr.periodWeek,
    ReportKind.month: tr.periodMonth,
    ReportKind.year: tr.periodYear,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.line,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final k in ReportKind.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: k == kind,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(k),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: k == kind ? AppColors.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _labels[k]!,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: k == kind
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: k == kind ? AppColors.ink : AppColors.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.totals});

  final CycleTotals totals;

  @override
  Widget build(BuildContext context) {
    final income = totals.income.value;
    final saved = income == 0
        ? null
        : (totals.net.value / income * 100).round();

    Widget tile(String label, String value, Color color, {Key? key}) =>
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    key: key,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

    return Row(
      children: [
        tile(
          tr.income,
          formatThb(totals.income, compact: true),
          AppColors.accent,
        ),
        const SizedBox(width: 10),
        tile(
          tr.expense,
          formatThb(totals.expense, compact: true),
          AppColors.expense,
        ),
        const SizedBox(width: 10),
        tile(
          tr.saved,
          saved == null ? '—' : '$saved%',
          (saved ?? 0) < 0 ? AppColors.expense : AppColors.ink,
          key: const Key('saved'),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    child: child,
  );
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.slices, required this.total});

  final List<CategorySpend> slices;
  final Satang total;

  @override
  Widget build(BuildContext context) {
    const size = 140.0;
    const ring = size / 2 * (1 - 0.68);
    final empty = total.value == 0;

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr.expenseByCategory,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              SizedBox.square(
                dimension: size,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        startDegreeOffset: -90,
                        sectionsSpace: 0,
                        centerSpaceRadius: size / 2 - ring,
                        pieTouchData: PieTouchData(enabled: false),
                        sections: empty
                            ? [
                                PieChartSectionData(
                                  value: 1,
                                  color: AppColors.line,
                                  radius: ring,
                                  showTitle: false,
                                ),
                              ]
                            : [
                                for (final s in slices)
                                  PieChartSectionData(
                                    value: s.total.value.toDouble(),
                                    color: Color(s.color),
                                    radius: ring,
                                    showTitle: false,
                                  ),
                              ],
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          tr.total,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            formatThb(total, compact: true),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: empty
                    ? Text(
                        tr.noExpensesInPeriod,
                        style: TextStyle(fontSize: 14, color: AppColors.muted),
                      )
                    : Column(
                        children: [
                          for (final (i, s) in slices.indexed) ...[
                            if (i > 0) const SizedBox(height: 10),
                            _LegendRow(
                              slice: s,
                              percent: (s.total.value / total.value * 100)
                                  .round(),
                            ),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.slice, required this.percent});

  final CategorySpend slice;
  final int percent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: Color(slice.color),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            slice.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14),
          ),
        ),
        Text(
          '$percent%',
          style: const TextStyle(fontSize: 14, color: AppColors.muted),
        ),
      ],
    );
  }
}

class _Trend extends StatelessWidget {
  const _Trend({required this.points});

  final List<TrendPoint> points;

  @override
  Widget build(BuildContext context) {
    final kind = points.isEmpty ? ReportKind.month : points.last.period.kind;
    final maxY = points.fold<int>(
      0,
      (m, p) => [
        m,
        p.totals.income.value,
        p.totals.expense.value,
      ].reduce((a, b) => a > b ? a : b),
    );

    BarChartRodData rod(Satang v, Color c) => BarChartRodData(
      toY: v.value.toDouble(),
      color: c,
      width: 12,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
    );

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr.lastNPeriods(points.isEmpty ? 6 : points.length, kind),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              _Key(color: AppColors.accent, label: tr.inShort),
              const SizedBox(width: 12),
              _Key(color: AppColors.expense, label: tr.outShort),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 150,
            child: BarChart(
              BarChartData(
                maxY: maxY == 0 ? 1 : maxY * 1.05,
                alignment: BarChartAlignment.spaceBetween,
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barTouchData: BarTouchData(enabled: false),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  topTitles: const AxisTitles(),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      getTitlesWidget: (value, meta) {
                        final i = value.toInt();
                        if (i < 0 || i >= points.length) {
                          return const SizedBox.shrink();
                        }
                        final last = i == points.length - 1;
                        return SideTitleWidget(
                          meta: meta,
                          space: 6,
                          child: Text(
                            points[i].period.shortLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: last
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: last ? AppColors.ink : AppColors.muted,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (final (i, p) in points.indexed)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 3,
                      barRods: [
                        rod(p.totals.income, AppColors.accent),
                        rod(p.totals.expense, AppColors.expense),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
    ],
  );
}

class _Insight extends StatelessWidget {
  const _Insight({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.sparkles, size: 20, color: AppColors.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              key: const Key('insight'),
              style: const TextStyle(fontSize: 14, color: AppColors.accent),
            ),
          ),
        ],
      ),
    );
  }
}
