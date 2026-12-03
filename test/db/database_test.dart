import 'package:drift/native.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/db/seed.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('seeds default categories and a cash account on create', () async {
    final cats = await db.select(db.categories).get();
    expect(
      cats.length,
      defaultExpenseCategories.length + defaultIncomeCategories.length,
    );
    final accounts = await db.select(db.accounts).get();
    expect(accounts.single.name, 'เงินสด');
  });

  test('rejects non-positive amounts', () async {
    final account = await db.select(db.accounts).getSingle();
    final cat = (await db.select(db.categories).get()).first;
    expect(
      () => db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              id: newId(),
              kind: EntryKind.expense,
              amount: 0,
              accountId: account.id,
              categoryId: cat.id,
              occurredOn: DateTime(2026, 12, 2),
            ),
          ),
      throwsA(anything),
    );
  });
}
