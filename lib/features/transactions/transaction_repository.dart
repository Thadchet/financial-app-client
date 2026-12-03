import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../core/period.dart';
import '../../db/database.dart';
import '../../db/providers.dart';

class NewTransaction {
  const NewTransaction({
    required this.kind,
    required this.amount,
    required this.accountId,
    required this.categoryId,
    required this.occurredOn,
    this.note = '',
  });

  final EntryKind kind;
  final Satang amount;
  final String accountId;
  final String categoryId;
  final DateTime occurredOn;
  final String note;
}

class CycleTotals {
  const CycleTotals({required this.income, required this.expense});

  static const zero = CycleTotals(income: Satang(0), expense: Satang(0));

  final Satang income;
  final Satang expense;

  Satang get net => income - expense;

  /// expense ÷ income, or null when there is no income to compare against.
  double? get spentRatio =>
      income.value == 0 ? null : expense.value / income.value;
}

class TransactionWithCategory {
  const TransactionWithCategory(this.tx, this.category, [this.account]);

  final TransactionRow tx;
  final CategoryRow category;

  /// Loaded only by queries that need it (the full list).
  final AccountRow? account;
}

/// Transactions of one day plus that day's net (income − expense).
class DayGroup {
  const DayGroup(this.day, this.items);

  final DateTime day;
  final List<TransactionWithCategory> items;

  Satang get net => Satang(
    items.fold(
      0,
      (sum, i) =>
          sum + (i.tx.kind == EntryKind.income ? i.tx.amount : -i.tx.amount),
    ),
  );
}

/// Groups rows that are already sorted newest-first into days.
List<DayGroup> groupByDay(List<TransactionWithCategory> sorted) {
  final groups = <DayGroup>[];
  for (final item in sorted) {
    final day = item.tx.occurredOn;
    if (groups.isEmpty || groups.last.day != day) {
      groups.add(DayGroup(day, [item]));
    } else {
      groups.last.items.add(item);
    }
  }
  return groups;
}

class TransactionRepository {
  TransactionRepository(this._db);

  final AppDatabase _db;

  /// Inserts the transaction, queues it for sync and remembers the account
  /// as the default for next time — all in one DB transaction.
  Future<String> add(NewTransaction tx) {
    if (tx.amount.value <= 0) {
      throw ArgumentError.value(tx.amount.value, 'amount', 'must be > 0');
    }
    final id = newId();
    final day = DateTime(
      tx.occurredOn.year,
      tx.occurredOn.month,
      tx.occurredOn.day,
    );
    return _db.transaction(() async {
      await _db
          .into(_db.transactions)
          .insert(
            TransactionsCompanion.insert(
              id: id,
              kind: tx.kind,
              amount: tx.amount.value,
              accountId: tx.accountId,
              categoryId: tx.categoryId,
              note: Value(tx.note.trim()),
              occurredOn: day,
            ),
          );
      await _db.enqueue('transactions', id);
      await _db.writeKv(KvKeys.lastAccountId, tx.accountId);
      return id;
    });
  }

  Future<TransactionRow?> getById(String id) => (_db.select(
    _db.transactions,
  )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull();

  /// Overwrites an existing transaction and queues it for sync.
  Future<void> update(String id, NewTransaction tx) {
    if (tx.amount.value <= 0) {
      throw ArgumentError.value(tx.amount.value, 'amount', 'must be > 0');
    }
    final day = DateTime(
      tx.occurredOn.year,
      tx.occurredOn.month,
      tx.occurredOn.day,
    );
    return _db.transaction(() async {
      final n =
          await (_db.update(
            _db.transactions,
          )..where((t) => t.id.equals(id))).write(
            TransactionsCompanion(
              kind: Value(tx.kind),
              amount: Value(tx.amount.value),
              accountId: Value(tx.accountId),
              categoryId: Value(tx.categoryId),
              note: Value(tx.note.trim()),
              occurredOn: Value(day),
              updatedAt: Value(DateTime.now()),
            ),
          );
      if (n == 0) throw StateError('Transaction $id not found');
      await _db.enqueue('transactions', id);
    });
  }

  /// Soft delete so the deletion can sync; [restore] undoes it.
  Future<void> delete(String id) => _setDeleted(id, DateTime.now());

  Future<void> restore(String id) => _setDeleted(id, null);

  Future<void> _setDeleted(String id, DateTime? at) => _db.transaction(
    () async {
      await (_db.update(_db.transactions)..where((t) => t.id.equals(id))).write(
        TransactionsCompanion(
          deletedAt: Value(at),
          updatedAt: Value(DateTime.now()),
        ),
      );
      await _db.enqueue('transactions', id);
    },
  );

  /// Income and expense totals for [cycle].
  Stream<CycleTotals> watchTotals(Cycle cycle) {
    return _db
        .customSelect(
          '''
          SELECT
            COALESCE(SUM(CASE WHEN kind = 'income'  THEN amount END), 0) AS income,
            COALESCE(SUM(CASE WHEN kind = 'expense' THEN amount END), 0) AS expense
          FROM transactions
          WHERE deleted_at IS NULL
            AND occurred_on >= ? AND occurred_on < ?
          ''',
          variables: [
            Variable.withDateTime(cycle.start),
            Variable.withDateTime(cycle.endExclusive),
          ],
          readsFrom: {_db.transactions},
        )
        .watchSingle()
        .map(
          (r) => CycleTotals(
            income: Satang(r.read<int>('income')),
            expense: Satang(r.read<int>('expense')),
          ),
        );
  }

  /// Newest first: by day, then by when it was entered.
  Stream<List<TransactionWithCategory>> watchRecent({int limit = 5}) {
    final t = _db.transactions;
    final c = _db.categories;
    final q = _db.select(t).join([innerJoin(c, c.id.equalsExp(t.categoryId))])
      ..where(t.deletedAt.isNull())
      ..orderBy([
        OrderingTerm.desc(t.occurredOn),
        OrderingTerm.desc(t.createdAt),
      ])
      ..limit(limit);
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          TransactionWithCategory(r.readTable(t), r.readTable(c)),
      ],
    );
  }

  /// All transactions in [range], newest first, optionally one kind only.
  Stream<List<TransactionWithCategory>> watchInRange(
    Cycle range, {
    EntryKind? kind,
  }) {
    final t = _db.transactions;
    final c = _db.categories;
    final a = _db.accounts;
    final q =
        _db.select(t).join([
            innerJoin(c, c.id.equalsExp(t.categoryId)),
            innerJoin(a, a.id.equalsExp(t.accountId)),
          ])
          ..where(
            t.deletedAt.isNull() &
                t.occurredOn.isBiggerOrEqualValue(range.start) &
                t.occurredOn.isSmallerThanValue(range.endExclusive) &
                (kind == null
                    ? const Constant(true)
                    : t.kind.equalsValue(kind)),
          )
          ..orderBy([
            OrderingTerm.desc(t.occurredOn),
            OrderingTerm.desc(t.createdAt),
          ]);
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          TransactionWithCategory(
            r.readTable(t),
            r.readTable(c),
            r.readTable(a),
          ),
      ],
    );
  }
}

final transactionRepositoryProvider = Provider(
  (ref) => TransactionRepository(ref.watch(databaseProvider)),
);

final cycleTotalsProvider = StreamProvider.autoDispose
    .family<CycleTotals, Cycle>(
      (ref, cycle) =>
          ref.watch(transactionRepositoryProvider).watchTotals(cycle),
    );

final recentTransactionsProvider =
    StreamProvider.autoDispose<List<TransactionWithCategory>>(
      (ref) => ref.watch(transactionRepositoryProvider).watchRecent(),
    );
