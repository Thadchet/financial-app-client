import 'dart:math' as math;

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
import '../transactions/transaction_repository.dart';
import 'budget_editor_sheet.dart';
import 'budget_progress.dart';
import 'budget_repository.dart';
import 'budget_widgets.dart';

String _baht(Satang s) => formatThb(s, compact: true);

final _expensesInCycleProvider = StreamProvider.autoDispose
    .family<List<TransactionWithCategory>, Cycle>(
      (ref, cycle) => ref
          .watch(transactionRepositoryProvider)
          .watchInRange(cycle, kind: EntryKind.expense),
    );

/// Design frame B3 รายละเอียดงบหมวด (MVP: ring, outlook and entries; the
/// daily chart and moving money between budgets come later).
class BudgetDetailScreen extends ConsumerWidget {
  const BudgetDetailScreen({super.key, required this.budgetId});

  final String budgetId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(budgetOverviewProvider);
    if (overview == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final line = [
      ?overview.total,
      ...overview.categories,
    ].where((l) => l.id == budgetId).firstOrNull;
    final title = line == null
        ? 'งบประมาณ'
        : line.isTotal
        ? 'งบรวม'
        : 'งบ${line.category!.name}';

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Row(
              children: [
                CircleIconButton(
                  icon: LucideIcons.chevronLeft,
                  tooltip: 'กลับ',
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                Expanded(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (line != null)
                  CircleIconButton(
                    icon: LucideIcons.pencil,
                    tooltip: 'แก้ไขงบ',
                    onPressed: () => showBudgetEditor(context, existing: line),
                  )
                else
                  const SizedBox(width: 48),
              ],
            ),
            const SizedBox(height: 20),
            if (line == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Text(
                  'ไม่พบงบนี้ อาจถูกลบไปแล้ว',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: AppColors.muted),
                ),
              )
            else ...[
              _RingCard(
                line: line,
                spent: line.isTotal ? overview.allExpense : line.spent,
                cycle: overview.cycle,
                today: ref.watch(clockProvider)(),
              ),
              const SizedBox(height: 24),
              _Entries(line: line, cycle: overview.cycle),
            ],
          ],
        ),
      ),
    );
  }
}

class _RingCard extends StatelessWidget {
  const _RingCard({
    required this.line,
    required this.spent,
    required this.cycle,
    required this.today,
  });

  final BudgetLine line;
  final Satang spent;
  final Cycle cycle;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final p = BudgetProgress(
      amount: line.amount,
      spent: spent,
      cycle: cycle,
      today: today,
    );
    final color = levelColor(p.level);
    final (bg, fg, text) = switch (p) {
      _ when p.level == BudgetLevel.over => (
        AppColors.expenseSoft,
        AppColors.expense,
        'เกินงบแล้ว ${_baht(Satang(-p.available.value))} '
            'ลองลดการใช้ในหมวดนี้จนจบรอบ',
      ),
      _ when p.runsOutOn != null => (
        AppColors.warnSoft,
        AppColors.warnInk,
        'ด้วยความเร็วนี้ จะเกินงบวันที่ '
            '${p.runsOutOn!.day} ${monthShortTh(p.runsOutOn!)} '
            'ลองใช้ไม่เกิน ${_baht(p.dailySafe)}/วัน',
      ),
      _ => (
        AppColors.accentSoft,
        AppColors.accent,
        'อยู่ในแผน ใช้ได้อีกวันละ ${_baht(p.dailySafe)} '
            '(${p.daysLeft} วันที่เหลือ)',
      ),
    };

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        children: [
          SizedBox.square(
            dimension: 180,
            child: CustomPaint(
              painter: _RingPainter(ratio: p.ratio, color: color),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${(p.ratio * 100).round()}%',
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${_baht(spent)} / ${_baht(line.amount)}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              text,
              key: const Key('budget-outlook'),
              style: TextStyle(fontSize: 13, color: fg, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.ratio, required this.color});

  final double ratio;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = AppColors.line;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * ratio.clamp(0.0, 1.0),
      false,
      track
        ..color = color
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.ratio != ratio || old.color != color;
}

class _Entries extends ConsumerWidget {
  const _Entries({required this.line, required this.cycle});

  final BudgetLine line;
  final Cycle cycle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(_expensesInCycleProvider(cycle)).value ?? const [];
    final items = line.isTotal
        ? all
        : all.where((i) => i.tx.categoryId == line.category!.id).toList();
    final now = ref.watch(clockProvider)();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          line.isTotal ? 'รายจ่ายรอบนี้' : 'รายการในหมวดนี้',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'ยังไม่มีรายจ่ายในรอบนี้',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: AppColors.muted),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.list),
            ),
            child: Column(
              children: [
                for (final i in items)
                  TransactionTile(
                    item: i,
                    now: now,
                    onTap: () => context.push(Routes.editTransaction(i.tx.id)),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
