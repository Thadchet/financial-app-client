import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:financial_wallet/core/money.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/features/budgets/budget_repository.dart';
import 'package:financial_wallet/features/transactions/transaction_repository.dart';
import 'package:financial_wallet/sync/sync_backend.dart';
import 'package:financial_wallet/sync/sync_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_backend.dart';

class _Device {
  _Device(FakeServer server, String user)
    : db = AppDatabase(NativeDatabase.memory()),
      backend = server.client(user) {
    engine = SyncEngine(db, backend);
  }

  final AppDatabase db;
  final FakeBackend backend;
  late final SyncEngine engine;

  TransactionRepository get txs => TransactionRepository(db);

  Future<String> addExpense(int baht, {String note = ''}) async {
    final account = (await db.select(db.accounts).get()).first;
    final cat = (await (db.select(
      db.categories,
    )..where((c) => c.kind.equalsValue(EntryKind.expense))).get()).first;
    return txs.add(
      NewTransaction(
        kind: EntryKind.expense,
        amount: Satang(baht * 100),
        accountId: account.id,
        categoryId: cat.id,
        occurredOn: DateTime(2026, 12, 1),
        note: note,
      ),
    );
  }

  Future<TransactionRow?> tx(String id) => (db.select(
    db.transactions,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<int> outboxCount() async => (await db.select(db.outbox).get()).length;

  /// Local edit with an explicit timestamp, for conflict tests.
  Future<void> setNote(String id, String note, DateTime at) =>
      db.transaction(() async {
        await (db.update(db.transactions)..where((t) => t.id.equals(id))).write(
          TransactionsCompanion(note: Value(note), updatedAt: Value(at)),
        );
        await db.enqueue('transactions', id);
      });
}

void main() {
  late FakeServer server;
  final devices = <_Device>[];

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  setUp(() => server = FakeServer());
  tearDown(() async {
    for (final d in devices) {
      await d.db.close();
    }
    devices.clear();
  });

  _Device device([String user = 'u1']) {
    final d = _Device(server, user);
    devices.add(d);
    return d;
  }

  test('a second device gets the data without duplicate defaults', () async {
    final a = device();
    final id = await a.addExpense(120, note: 'ข้าวมันไก่');
    final first = await a.engine.sync();
    expect(first.pushed, 12, reason: '10 categories + เงินสด + 1 entry');
    expect(await a.outboxCount(), 0);
    expect(server.rowsOf(SyncTable.transactions).single['note'], 'ข้าวมันไก่');

    final b = device();
    await b.engine.sync();
    final onB = await b.tx(id);
    expect(onB!.note, 'ข้าวมันไก่');
    expect(onB.serverSeq, isNotNull);
    expect(onB.userId, 'u1');
    expect(await b.db.select(b.db.categories).get(), hasLength(10));
    expect(await b.db.select(b.db.accounts).get(), hasLength(1));
    expect(server.rowsOf(SyncTable.categories), hasLength(10));
    expect(await b.outboxCount(), 0);

    // Nothing new: a quiet sync moves nothing.
    final again = await b.engine.sync();
    expect(again.pushed, 0);
  });

  test('edits and deletes travel both ways', () async {
    final a = device();
    final id = await a.addExpense(50);
    await a.engine.sync();
    final b = device();
    await b.engine.sync();

    await b.txs.update(
      id,
      NewTransaction(
        kind: EntryKind.expense,
        amount: const Satang(7500),
        accountId: (await b.tx(id))!.accountId,
        categoryId: (await b.tx(id))!.categoryId,
        occurredOn: DateTime(2026, 12, 2),
      ),
    );
    await b.engine.sync();
    await a.engine.sync();
    final onA = await a.tx(id);
    expect(onA!.amount, 7500);
    expect(onA.occurredOn, DateTime(2026, 12, 2));

    await a.txs.delete(id);
    await a.engine.sync();
    await b.engine.sync();
    expect((await b.tx(id))!.deletedAt, isNotNull);
  });

  test('conflicting offline edits: newest wins everywhere', () async {
    final a = device();
    final id = await a.addExpense(50);
    await a.engine.sync();
    final b = device();
    await b.engine.sync();

    // Edits must be newer than the row's creation (real clock), so offset
    // from now instead of fixed dates.
    DateTime at(int h) => DateTime.now().toUtc().add(Duration(hours: h));
    await a.setNote(id, 'from A', at(1));
    await b.setNote(id, 'from B (newer)', at(2));

    await b.engine.sync(); // server: B
    await a.engine.sync(); // A's older edit loses on pull
    expect((await a.tx(id))!.note, 'from B (newer)');
    expect(await a.outboxCount(), 0);
    expect(
      server.rowsOf(SyncTable.transactions).single['note'],
      'from B (newer)',
    );

    // Other order: an older push is refused by the server.
    await a.setNote(id, 'A again', at(4));
    await b.setNote(id, 'B stale', at(3));
    await a.engine.sync();
    await b.engine.sync();
    expect((await b.tx(id))!.note, 'A again');
    expect(server.rowsOf(SyncTable.transactions).single['note'], 'A again');
  });

  test('offline: nothing is lost and the next run catches up', () async {
    final a = device();
    await a.addExpense(30);
    a.backend.failNext = Exception('offline');
    await expectLater(a.engine.sync(), throwsException);
    expect(await a.outboxCount(), 1);
    expect(await a.db.readKv(KvKeys.lastSyncAt), isNull);

    await a.engine.sync();
    expect(await a.outboxCount(), 0);
    expect(server.rowsOf(SyncTable.transactions), hasLength(1));
    expect(await a.db.readKv(KvKeys.lastSyncAt), isNotNull);
  });

  test('concurrent calls share one run', () async {
    final a = device();
    await a.addExpense(30);
    await Future.wait([a.engine.sync(), a.engine.sync()]);
    expect(a.backend.pushCalls, 3, reason: 'one push per table');
  });

  test('signed out cannot sync', () async {
    final a = device()..backend.userId = null;
    await expectLater(a.engine.sync(), throwsA(isA<SyncSignedOut>()));
  });

  test('"bring local data" off drops guest entries only', () async {
    final a = device();
    await a.addExpense(99, note: 'synced');
    await a.engine.sync();

    final b = device();
    final guest = await b.addExpense(10, note: 'guest');
    await (b.db.update(b.db.transactions)..where((t) => t.id.equals(guest)))
        .write(TransactionsCompanion(createdAt: Value(DateTime(2026, 12, 1))));
    await b.db.writeKv(KvKeys.mergeLocalData, '0');
    await b.db.writeKv(
      KvKeys.signedInAt,
      DateTime(2026, 12, 2).toUtc().toIso8601String(),
    );
    final after = await b.addExpense(20, note: 'after sign-in');

    await b.engine.sync();
    expect(await b.tx(guest), isNull);
    expect((await b.tx(after))!.serverSeq, isNotNull);
    expect(
      server.rowsOf(SyncTable.transactions).map((r) => r['note']),
      unorderedEquals(['synced', 'after sign-in']),
    );
    expect(server.rowsOf(SyncTable.categories), hasLength(10));
    expect(await b.db.select(b.db.accounts).get(), hasLength(1));
  });

  test(
    '"bring local data" on keeps guest entries under server defaults',
    () async {
      final a = device();
      await a.engine.sync();
      final serverCash = server.rowsOf(SyncTable.accounts).single['id'];

      final b = device();
      final guest = await b.addExpense(10, note: 'guest');
      await b.engine.sync();
      final row = (await b.tx(guest))!;
      expect(row.accountId, serverCash, reason: 'folded into server เงินสด');
      expect(row.serverSeq, isNotNull);
      expect(server.rowsOf(SyncTable.accounts), hasLength(1));
      expect(
        server.rowsOf(SyncTable.transactions).single['account_id'],
        serverCash,
      );
    },
  );

  test('guest budgets follow folded categories and fold by category', () async {
    Future<String> food(AppDatabase db) async => (await (db.select(
      db.categories,
    )..where((c) => c.name.equals('อาหาร'))).getSingle()).id;

    final a = device();
    await BudgetRepository(a.db).set(await food(a.db), Satang(800000));
    await BudgetRepository(a.db).set(null, Satang(3000000));
    await a.engine.sync();
    final serverFood = await food(a.db);

    final b = device();
    final guestFood = await food(b.db);
    await BudgetRepository(b.db).set(guestFood, Satang(500000));
    await BudgetRepository(b.db).set('missing', Satang(100));
    await b.engine.sync();

    final onB = await (b.db.select(
      b.db.budgets,
    )..where((x) => x.deletedAt.isNull())).get();
    expect(onB.map((x) => x.categoryId).toSet(), {serverFood, null, 'missing'});
    expect(
      onB.firstWhere((x) => x.categoryId == serverFood).amount,
      800000,
      reason: 'guest food budget folded into the server one',
    );
    expect(server.rowsOf(SyncTable.budgets), hasLength(3));
  });

  test('accounts of different users stay apart', () async {
    final a = device('u1');
    await a.addExpense(10);
    await a.engine.sync();
    final other = device('u2');
    await other.engine.sync();
    expect(await other.db.select(other.db.transactions).get(), isEmpty);
    expect(server.rowsOf(SyncTable.categories), hasLength(20));
  });
}
