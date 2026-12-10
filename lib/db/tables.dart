import 'package:drift/drift.dart';

/// Columns every synced row carries.
///
/// - [id] is a client-generated UUID v4, so rows created offline (or as a
///   guest) never collide when pushed to the server.
/// - [userId] is null for guest data; filled in when the user signs in.
/// - [deletedAt] is a soft delete so deletions can sync.
/// - [serverSeq] is the server's change sequence; null = never pushed.
mixin SyncColumns on Table {
  TextColumn get id => text()();
  TextColumn get userId => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get serverSeq => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

enum AccountType { cash, ewallet, bank, credit }

enum EntryKind { expense, income }

@DataClassName('AccountRow')
class Accounts extends Table with SyncColumns {
  TextColumn get type => textEnum<AccountType>()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  TextColumn get icon => text()();
  IntColumn get color => integer()();

  /// Satang. Balance = openingBalance + Σ transactions.
  IntColumn get openingBalance => integer().withDefault(const Constant(0))();
  IntColumn get sort => integer().withDefault(const Constant(0))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
}

@DataClassName('CategoryRow')
class Categories extends Table with SyncColumns {
  TextColumn get kind => textEnum<EntryKind>()();
  TextColumn get name => text().withLength(min: 1, max: 40)();
  TextColumn get icon => text()();
  IntColumn get color => integer()();
  IntColumn get sort => integer().withDefault(const Constant(0))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
}

@DataClassName('TransactionRow')
class Transactions extends Table with SyncColumns {
  TextColumn get kind => textEnum<EntryKind>()();

  /// Satang, always positive. Direction comes from [kind].
  // Drift's documented pattern for column CHECK constraints.
  // ignore: recursive_getters
  IntColumn get amount => integer().check(amount.isBiggerThanValue(0))();
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get categoryId => text().references(Categories, #id)();
  TextColumn get note => text().withDefault(const Constant(''))();

  /// Local calendar date (midnight) the entry belongs to.
  DateTimeColumn get occurredOn => dateTime()();
}

/// A spending limit per budget cycle ("รอบเดือน"), for one expense category
/// or, when [categoryId] is null, for all expenses ("งบรวม").
///
/// At most one live budget per category is expected; if two devices create
/// one offline, readers keep the most recently updated.
@DataClassName('BudgetRow')
class Budgets extends Table with SyncColumns {
  /// No foreign key: a budget may arrive from the server before its
  /// category does.
  TextColumn get categoryId => text().nullable()();

  /// Satang per cycle, always positive.
  // ignore: recursive_getters
  IntColumn get amount => integer().check(amount.isBiggerThanValue(0))();
}

/// Pending local changes waiting to be pushed by the sync engine.
@DataClassName('OutboxRow')
class Outbox extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get entity =>
      text()(); // 'accounts' | 'categories' | 'transactions' | 'budgets'
  TextColumn get rowId => text()();
  DateTimeColumn get queuedAt => dateTime().withDefault(currentDateAndTime)();
}

/// Small key/value store: pull cursor, last sync time, settings.
@DataClassName('KvRow')
class Kv extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
