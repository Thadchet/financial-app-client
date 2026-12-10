import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../core/period.dart';
import '../../db/database.dart';
import '../../db/providers.dart';
import '../settings/settings_providers.dart';
import '../transactions/transaction_repository.dart';

/// One live budget with what was spent against it in a cycle.
class BudgetLine {
  const BudgetLine({
    required this.id,
    required this.amount,
    required this.spent,
    this.category,
  });

  final String id;
  final Satang amount;
  final Satang spent;

  /// Null for the overall budget ("งบรวม").
  final CategoryRow? category;

  bool get isTotal => category == null;
}

/// Everything the budget overview (B1) shows for one cycle.
class BudgetOverview {
  const BudgetOverview({
    required this.cycle,
    required this.total,
    required this.categories,
    required this.allExpense,
  });

  final Cycle cycle;

  /// The overall budget, if one is set.
  final BudgetLine? total;

  /// Category budgets, fullest first.
  final List<BudgetLine> categories;

  /// Every expense in the cycle, budgeted or not.
  final Satang allExpense;

  bool get isEmpty => total == null && categories.isEmpty;

  /// Expense in categories that have no budget.
  Satang get unbudgeted => Satang(
    allExpense.value - categories.fold(0, (s, l) => s + l.spent.value),
  );

  /// What the summary card measures: the overall budget against all
  /// expense, or else the category budgets added up.
  ({Satang amount, Satang spent}) get headline => total != null
      ? (amount: total!.amount, spent: allExpense)
      : (
          amount: Satang(categories.fold(0, (s, l) => s + l.amount.value)),
          spent: Satang(categories.fold(0, (s, l) => s + l.spent.value)),
        );
}

class BudgetRepository {
  BudgetRepository(this._db);

  final AppDatabase _db;

  /// Live budgets with their spend in [cycle]. Budgets of removed categories
  /// are left out; if two exist for one category (made offline on two
  /// devices), the most recently updated wins.
  Stream<List<BudgetLine>> watchLines(Cycle cycle) {
    return _db
        .customSelect(
          '''
          SELECT b.id AS budget_id, b.amount AS budget_amount,
                 b.category_id AS budget_category, c.*,
                 (SELECT COALESCE(SUM(t.amount), 0) FROM transactions t
                   WHERE t.deleted_at IS NULL AND t.kind = 'expense'
                     AND t.occurred_on >= ? AND t.occurred_on < ?
                     AND (b.category_id IS NULL
                          OR t.category_id = b.category_id)) AS spent
          FROM budgets b
          LEFT JOIN categories c ON c.id = b.category_id
          WHERE b.deleted_at IS NULL
            AND (b.category_id IS NULL OR (c.id IS NOT NULL
                 AND c.deleted_at IS NULL AND c.archived = 0
                 AND c.kind = 'expense'))
          ORDER BY b.updated_at DESC, b.id
          ''',
          variables: [
            Variable.withDateTime(cycle.start),
            Variable.withDateTime(cycle.endExclusive),
          ],
          readsFrom: {_db.budgets, _db.categories, _db.transactions},
        )
        .watch()
        .map((rows) {
          final seen = <String?>{};
          return [
            for (final r in rows)
              if (seen.add(r.read<String?>('budget_category')))
                BudgetLine(
                  id: r.read<String>('budget_id'),
                  amount: Satang(r.read<int>('budget_amount')),
                  spent: Satang(r.read<int>('spent')),
                  category: r.read<String?>('budget_category') == null
                      ? null
                      : _db.categories.map(r.data),
                ),
          ];
        });
  }

  Future<BudgetRow?> forCategory(String? categoryId) =>
      (_db.select(_db.budgets)
            ..where(
              (b) =>
                  b.deletedAt.isNull() &
                  (categoryId == null
                      ? b.categoryId.isNull()
                      : b.categoryId.equals(categoryId)),
            )
            ..orderBy([(b) => OrderingTerm.desc(b.updatedAt)])
            ..limit(1))
          .getSingleOrNull();

  /// Sets the budget of a category (null = overall), creating it or
  /// replacing the amount. Returns the budget id.
  Future<String> set(String? categoryId, Satang amount) {
    assert(amount.value > 0);
    return _db.transaction(() async {
      final existing = await forCategory(categoryId);
      if (existing != null) {
        await _write(
          existing.id,
          BudgetsCompanion(amount: Value(amount.value)),
        );
        return existing.id;
      }
      final id = newId();
      await _db
          .into(_db.budgets)
          .insert(
            BudgetsCompanion.insert(
              id: id,
              categoryId: Value(categoryId),
              amount: amount.value,
            ),
          );
      await _db.enqueue('budgets', id);
      return id;
    });
  }

  Future<void> delete(String id) =>
      _write(id, BudgetsCompanion(deletedAt: Value(DateTime.now())));

  Future<void> restore(String id) =>
      _write(id, const BudgetsCompanion(deletedAt: Value(null)));

  Future<void> _write(String id, BudgetsCompanion changes) =>
      _db.transaction(() async {
        await (_db.update(_db.budgets)..where((b) => b.id.equals(id))).write(
          changes.copyWith(updatedAt: Value(DateTime.now())),
        );
        await _db.enqueue('budgets', id);
      });

  /// Average expense per cycle over up to three cycles before [cycle], for
  /// one category or (null) all expense. Cycles before the first recorded
  /// expense don't count. Null when there is no history.
  Future<Satang?> averageSpend(
    String? categoryId,
    Cycle cycle,
    int startDay,
  ) async {
    final first = await _db
        .customSelect(
          "SELECT MIN(occurred_on) AS d FROM transactions "
          "WHERE deleted_at IS NULL AND kind = 'expense'",
          readsFrom: {_db.transactions},
        )
        .map((r) => r.read<DateTime?>('d'))
        .getSingle();
    if (first == null || !first.isBefore(cycle.start)) return null;

    var total = 0;
    var cycles = 0;
    var c = cycle;
    for (var i = 0; i < 3; i++) {
      c = c.previous(startDay);
      if (!c.endExclusive.isAfter(first)) break;
      final sum = await _db
          .customSelect(
            "SELECT COALESCE(SUM(amount), 0) AS s FROM transactions "
            "WHERE deleted_at IS NULL AND kind = 'expense' "
            "AND occurred_on >= ? AND occurred_on < ? "
            "${categoryId == null ? '' : 'AND category_id = ?'}",
            variables: [
              Variable.withDateTime(c.start),
              Variable.withDateTime(c.endExclusive),
              if (categoryId != null) Variable(categoryId),
            ],
            readsFrom: {_db.transactions},
          )
          .map((r) => r.read<int>('s'))
          .getSingle();
      total += sum;
      cycles++;
    }
    if (cycles == 0) return null;
    return Satang((total / cycles / 100).round() * 100); // whole baht
  }
}

final budgetRepositoryProvider = Provider(
  (ref) => BudgetRepository(ref.watch(databaseProvider)),
);

final _budgetLinesProvider = StreamProvider.autoDispose
    .family<List<BudgetLine>, Cycle>(
      (ref, cycle) => ref.watch(budgetRepositoryProvider).watchLines(cycle),
    );

/// B1 data for the current cycle. Null while loading.
final budgetOverviewProvider = Provider.autoDispose<BudgetOverview?>((ref) {
  final cycle = ref.watch(currentCycleProvider);
  if (cycle == null) return null;
  final lines = ref.watch(_budgetLinesProvider(cycle)).value;
  final totals = ref.watch(cycleTotalsProvider(cycle)).value;
  if (lines == null || totals == null) return null;
  double ratio(BudgetLine l) => l.spent.value / l.amount.value;
  final categories = lines.where((l) => !l.isTotal).toList()
    ..sort((a, b) => ratio(b).compareTo(ratio(a)));
  return BudgetOverview(
    cycle: cycle,
    total: lines.where((l) => l.isTotal).firstOrNull,
    categories: categories,
    allExpense: totals.expense,
  );
});
