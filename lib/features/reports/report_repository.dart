import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../db/database.dart';
import '../../db/providers.dart';
import '../transactions/transaction_repository.dart';
import 'report_period.dart';
import '../../l10n/strings.dart';

class CategorySpend {
  const CategorySpend({
    required this.name,
    required this.color,
    required this.total,
    this.categoryId,
  });

  /// Null for the merged "อื่นๆ" slice.
  final String? categoryId;
  final String name;
  final int color;
  final Satang total;
}

class TrendPoint {
  const TrendPoint(this.period, this.totals);

  final ReportPeriod period;
  final CycleTotals totals;
}

const otherSliceColor = 0xFF9CA3AF;

/// Keeps the [keep] largest slices and merges the rest into "อื่นๆ".
List<CategorySpend> topWithOther(List<CategorySpend> sorted, {int keep = 4}) {
  if (sorted.length <= keep + 1) return sorted;
  final rest = sorted.skip(keep).fold(0, (sum, c) => sum + c.total.value);
  return [
    ...sorted.take(keep),
    CategorySpend(name: tr.other, color: otherSliceColor, total: Satang(rest)),
  ];
}

class ReportRepository {
  ReportRepository(this._db);

  final AppDatabase _db;

  /// Expense per category, largest first.
  Stream<List<CategorySpend>> watchExpenseByCategory(ReportPeriod p) {
    return _db
        .customSelect(
          '''
          SELECT c.id, c.name, c.color, SUM(t.amount) AS total
          FROM transactions t
          JOIN categories c ON c.id = t.category_id
          WHERE t.deleted_at IS NULL AND t.kind = 'expense'
            AND t.occurred_on >= ? AND t.occurred_on < ?
          GROUP BY c.id
          ORDER BY total DESC, c.sort
          ''',
          variables: [
            Variable.withDateTime(p.start),
            Variable.withDateTime(p.endExclusive),
          ],
          readsFrom: {_db.transactions, _db.categories},
        )
        .watch()
        .map(
          (rows) => [
            for (final r in rows)
              CategorySpend(
                categoryId: r.read<String>('id'),
                name: r.read<String>('name'),
                color: r.read<int>('color'),
                total: Satang(r.read<int>('total')),
              ),
          ],
        );
  }

  /// Income/expense for each of [periods] (contiguous, oldest first) in one query.
  Stream<List<TrendPoint>> watchTrend(List<ReportPeriod> periods) {
    final from = periods.first.start;
    final to = periods.last.endExclusive;
    return _db
        .customSelect(
          '''
          SELECT occurred_on, kind, SUM(amount) AS total
          FROM transactions
          WHERE deleted_at IS NULL AND occurred_on >= ? AND occurred_on < ?
          GROUP BY occurred_on, kind
          ''',
          variables: [Variable.withDateTime(from), Variable.withDateTime(to)],
          readsFrom: {_db.transactions},
        )
        .watch()
        .map((rows) {
          final income = List.filled(periods.length, 0);
          final expense = List.filled(periods.length, 0);
          for (final r in rows) {
            final day = r.read<DateTime>('occurred_on');
            final i = periods.indexWhere((p) => p.contains(day));
            if (i < 0) continue;
            final total = r.read<int>('total');
            if (r.read<String>('kind') == EntryKind.income.name) {
              income[i] += total;
            } else {
              expense[i] += total;
            }
          }
          return [
            for (var i = 0; i < periods.length; i++)
              TrendPoint(
                periods[i],
                CycleTotals(
                  income: Satang(income[i]),
                  expense: Satang(expense[i]),
                ),
              ),
          ];
        });
  }
}

final reportRepositoryProvider = Provider(
  (ref) => ReportRepository(ref.watch(databaseProvider)),
);

final expenseByCategoryProvider = StreamProvider.autoDispose
    .family<List<CategorySpend>, ReportPeriod>(
      (ref, p) => ref.watch(reportRepositoryProvider).watchExpenseByCategory(p),
    );

final trendProvider = StreamProvider.autoDispose
    .family<List<TrendPoint>, ReportPeriod>(
      (ref, p) => ref.watch(reportRepositoryProvider).watchTrend(p.trailing(6)),
    );
