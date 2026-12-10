import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../db/database.dart';
import '../../db/providers.dart';
import '../../l10n/strings.dart';

class AccountWithBalance {
  const AccountWithBalance(this.account, this.balance);

  final AccountRow account;

  /// openingBalance + income − expense. Negative for a credit card with an
  /// outstanding amount ("ยอดค้าง").
  final Satang balance;
}

const maxAccountName = 30;

/// Why an account name was rejected.
enum AccountNameError { empty, tooLong, duplicate }

class AccountDraft {
  const AccountDraft({
    required this.type,
    required this.name,
    required this.color,
    this.openingBalance = const Satang(0),
  });

  final AccountType type;
  final String name;
  final int color;

  /// Negative for a credit card that already has an outstanding amount.
  final Satang openingBalance;
}

/// Icon stored for each account type (Lucide names).
String accountIconFor(AccountType type) => switch (type) {
  AccountType.cash => 'banknote',
  AccountType.ewallet => 'smartphone',
  AccountType.bank => 'landmark',
  AccountType.credit => 'credit-card',
};

String accountTypeLabel(AccountType type) => switch (type) {
  AccountType.cash => tr.cash,
  AccountType.ewallet => 'e-Wallet',
  AccountType.bank => tr.bankAccount,
  AccountType.credit => tr.creditCard,
};

/// "฿2,340", or "ยอดค้าง ฿8,450" / "ไม่มียอดค้าง" for a credit card.
String accountBalanceLabel(AccountWithBalance item) {
  if (item.account.type == AccountType.credit) {
    final owed = Satang(-item.balance.value);
    return owed.value > 0
        ? tr.owed(formatThb(owed, compact: true))
        : tr.nothingOwed;
  }
  return formatThb(item.balance, compact: true);
}

class AccountRepository {
  AccountRepository(this._db);

  final AppDatabase _db;

  Stream<List<AccountWithBalance>> watchWithBalances() {
    return _db
        .customSelect(
          '''
          SELECT a.*,
                 a.opening_balance + COALESCE(SUM(
                   CASE t.kind WHEN 'income' THEN t.amount ELSE -t.amount END
                 ), 0) AS balance
          FROM accounts a
          LEFT JOIN transactions t
                 ON t.account_id = a.id AND t.deleted_at IS NULL
          WHERE a.deleted_at IS NULL AND a.archived = 0
          GROUP BY a.id
          ORDER BY a.sort, a.created_at
          ''',
          readsFrom: {_db.accounts, _db.transactions},
        )
        .watch()
        .map(
          (rows) => [
            for (final r in rows)
              AccountWithBalance(
                _db.accounts.map(r.data),
                Satang(r.read<int>('balance')),
              ),
          ],
        );
  }

  Future<String?> lastUsedAccountId() => _db.readKv(KvKeys.lastAccountId);

  /// Any account by id, archived ones included (for editing old entries).
  Stream<AccountRow?> watchById(String id) => (_db.select(
    _db.accounts,
  )..where((a) => a.id.equals(id))).watchSingleOrNull();

  Future<AccountNameError?> validateName(
    String name, {
    String? exceptId,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return AccountNameError.empty;
    if (trimmed.characters.length > maxAccountName) {
      return AccountNameError.tooLong;
    }
    final lower = trimmed.toLowerCase();
    final rows = await (_db.select(
      _db.accounts,
    )..where((a) => a.deletedAt.isNull() & a.archived.equals(false))).get();
    final taken = rows.any(
      (a) => a.id != exceptId && a.name.trim().toLowerCase() == lower,
    );
    return taken ? AccountNameError.duplicate : null;
  }

  /// Appends after the last account. Returns the new id.
  Future<String> add(AccountDraft d) => _db.transaction(() async {
    final maxSort = _db.accounts.sort.max();
    final row = await (_db.selectOnly(
      _db.accounts,
    )..addColumns([maxSort])).getSingle();
    final id = newId();
    await _db
        .into(_db.accounts)
        .insert(
          AccountsCompanion.insert(
            id: id,
            type: d.type,
            name: d.name.trim(),
            icon: accountIconFor(d.type),
            color: d.color,
            openingBalance: Value(d.openingBalance.value),
            sort: Value((row.read(maxSort) ?? -1) + 1),
          ),
        );
    await _db.enqueue('accounts', id);
    return id;
  });

  Future<void> update(String id, AccountDraft d) => _write(
    id,
    AccountsCompanion(
      type: Value(d.type),
      name: Value(d.name.trim()),
      icon: Value(accountIconFor(d.type)),
      color: Value(d.color),
      openingBalance: Value(d.openingBalance.value),
    ),
  );

  /// Number of accounts that can still be picked. The last one can't be
  /// archived, so a transaction always has somewhere to go.
  Future<int> activeCount() async =>
      (await (_db.select(_db.accounts)
                ..where((a) => a.deletedAt.isNull() & a.archived.equals(false)))
              .get())
          .length;

  Future<void> archive(String id) =>
      _write(id, const AccountsCompanion(archived: Value(true)));

  Future<void> unarchive(String id) =>
      _write(id, const AccountsCompanion(archived: Value(false)));

  Future<void> reorder(List<String> orderedIds) => _db.transaction(() async {
    for (final (i, id) in orderedIds.indexed) {
      await _write(id, AccountsCompanion(sort: Value(i)));
    }
  });

  Future<void> _write(String id, AccountsCompanion c) =>
      _db.transaction(() async {
        await (_db.update(_db.accounts)..where((t) => t.id.equals(id))).write(
          c.copyWith(updatedAt: Value(DateTime.now())),
        );
        await _db.enqueue('accounts', id);
      });
}

final accountRepositoryProvider = Provider(
  (ref) => AccountRepository(ref.watch(databaseProvider)),
);

final accountsWithBalanceProvider =
    StreamProvider.autoDispose<List<AccountWithBalance>>(
      (ref) => ref.watch(accountRepositoryProvider).watchWithBalances(),
    );

final lastUsedAccountIdProvider = FutureProvider.autoDispose<String?>(
  (ref) => ref.watch(accountRepositoryProvider).lastUsedAccountId(),
);

final accountByIdProvider = StreamProvider.autoDispose
    .family<AccountRow?, String>(
      (ref, id) => ref.watch(accountRepositoryProvider).watchById(id),
    );
