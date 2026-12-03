import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:financial_wallet/core/money.dart';
import 'package:financial_wallet/core/period.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/features/accounts/account_repository.dart';
import 'package:financial_wallet/features/transactions/transaction_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late TransactionRepository txRepo;
  late AccountRepository accountRepo;
  late AccountRow cash;
  late CategoryRow food;
  late CategoryRow salary;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    txRepo = TransactionRepository(db);
    accountRepo = AccountRepository(db);
    cash = await db.select(db.accounts).getSingle();
    final cats = await db.select(db.categories).get();
    food = cats.firstWhere((c) => c.name == 'อาหาร');
    salary = cats.firstWhere((c) => c.name == 'เงินเดือน');
  });
  tearDown(() => db.close());

  NewTransaction tx(EntryKind kind, int satang, CategoryRow cat) =>
      NewTransaction(
        kind: kind,
        amount: Satang(satang),
        accountId: cash.id,
        categoryId: cat.id,
        occurredOn: DateTime(2026, 12, 2, 12, 30),
        note: '  ข้าวมันไก่ + น้ำ  ',
      );

  test('add stores row, queues outbox, remembers account', () async {
    final id = await txRepo.add(tx(EntryKind.expense, 35000, food));

    final row = await (db.select(
      db.transactions,
    )..where((t) => t.id.equals(id))).getSingle();
    expect(row.amount, 35000);
    expect(row.note, 'ข้าวมันไก่ + น้ำ');
    expect(row.occurredOn, DateTime(2026, 12, 2), reason: 'time is stripped');
    expect(row.userId, isNull, reason: 'guest data');

    final outbox = await db.select(db.outbox).get();
    expect(outbox.single.rowId, id);
    expect(outbox.single.entity, 'transactions');

    expect(await accountRepo.lastUsedAccountId(), cash.id);
  });

  test('rejects zero amount before touching the DB', () async {
    expect(
      () => txRepo.add(tx(EntryKind.expense, 0, food)),
      throwsArgumentError,
    );
    expect(await db.select(db.outbox).get(), isEmpty);
  });

  NewTransaction on(
    DateTime day,
    EntryKind kind,
    int satang,
    CategoryRow cat,
  ) => NewTransaction(
    kind: kind,
    amount: Satang(satang),
    accountId: cash.id,
    categoryId: cat.id,
    occurredOn: day,
  );

  test(
    'cycle totals include start day, exclude end day and deleted rows',
    () async {
      final cycle = cycleFor(DateTime(2026, 12, 3), 25); // 25 Nov → 24 Dec
      await txRepo.add(
        on(DateTime(2026, 11, 24), EntryKind.expense, 100, food),
      ); // before
      await txRepo.add(
        on(DateTime(2026, 11, 25), EntryKind.expense, 200, food),
      ); // first day
      await txRepo.add(
        on(DateTime(2026, 12, 24), EntryKind.income, 5000, salary),
      ); // last day
      await txRepo.add(
        on(DateTime(2026, 12, 25), EntryKind.expense, 400, food),
      ); // after
      final deleted = await txRepo.add(
        on(DateTime(2026, 12, 1), EntryKind.expense, 800, food),
      );
      await (db.update(
        db.transactions,
      )..where((t) => t.id.equals(deleted))).write(
        TransactionsCompanion(deletedAt: Value(DateTime(2026, 12, 2))),
      );

      final totals = await txRepo.watchTotals(cycle).first;
      expect(totals.expense.value, 200);
      expect(totals.income.value, 5000);
      expect(totals.net.value, 4800);
      expect(totals.spentRatio, closeTo(0.04, 1e-9));
    },
  );

  test('no income → spentRatio is null', () async {
    final cycle = cycleFor(DateTime(2026, 12, 3), 1);
    expect((await txRepo.watchTotals(cycle).first).spentRatio, isNull);
  });

  test('recent: newest day first, then newest entry, with category', () async {
    final older = await txRepo.add(
      on(DateTime(2026, 12, 1), EntryKind.expense, 100, food),
    );
    final first = await txRepo.add(
      on(DateTime(2026, 12, 3), EntryKind.expense, 100, food),
    );
    // createdAt has 1s resolution in SQLite; make the second entry clearly later.
    final second = await txRepo.add(
      on(DateTime(2026, 12, 3), EntryKind.income, 100, salary),
    );
    await (db.update(db.transactions)..where((t) => t.id.equals(second))).write(
      TransactionsCompanion(createdAt: Value(DateTime(2030))),
    );

    final recent = await txRepo.watchRecent().first;
    expect(recent.map((r) => r.tx.id), [second, first, older]);
    expect(recent.first.category.name, 'เงินเดือน');
  });

  test('account balance = opening + income − expense', () async {
    await txRepo.add(tx(EntryKind.income, 4200000, salary));
    await txRepo.add(tx(EntryKind.expense, 35000, food));

    final accounts = await accountRepo.watchWithBalances().first;
    expect(accounts.single.balance.value, 4200000 - 35000);
  });
}
