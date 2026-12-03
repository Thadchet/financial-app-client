import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:financial_wallet/core/clock.dart';
import 'package:financial_wallet/core/date_th.dart';
import 'package:financial_wallet/core/money.dart';
import 'package:financial_wallet/core/period.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/db/providers.dart';
import 'package:financial_wallet/features/transactions/transaction_repository.dart';
import 'package:financial_wallet/features/transactions/transactions_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  late AppDatabase db;
  final now = DateTime(2026, 12, 3, 9);

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await initializeDateFormatting('th_TH');
  });
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> add(
    DateTime day,
    EntryKind kind,
    int satang,
    String category, {
    String note = '',
  }) async {
    final account = await db.select(db.accounts).getSingle();
    final cat = (await db.select(db.categories).get()).firstWhere(
      (c) => c.name == category,
    );
    await TransactionRepository(db).add(
      NewTransaction(
        kind: kind,
        amount: Satang(satang),
        accountId: account.id,
        categoryId: cat.id,
        occurredOn: day,
        note: note,
      ),
    );
  }

  Future<void> seed() async {
    await add(
      DateTime(2026, 11, 20),
      EntryKind.expense,
      5000,
      'กาแฟ',
      note: 'ลาเต้',
    );
    await add(DateTime(2026, 12, 1), EntryKind.income, 4200000, 'เงินเดือน');
    await add(
      DateTime(2026, 12, 1),
      EntryKind.expense,
      4700,
      'เดินทาง',
      note: 'BTS',
    );
    await add(
      DateTime(2026, 12, 3),
      EntryKind.expense,
      12000,
      'อาหาร',
      note: 'ข้าวมันไก่',
    );
  }

  test('dayHeaderTh', () {
    expect(dayHeaderTh(DateTime(2026, 12, 3), now: now), 'วันนี้');
    expect(dayHeaderTh(DateTime(2026, 12, 2), now: now), 'เมื่อวาน');
    expect(dayHeaderTh(DateTime(2026, 12, 1), now: now), 'อ. 1 ธ.ค.');
    expect(dayHeaderTh(DateTime(2025, 12, 1), now: now), 'จ. 1 ธ.ค. 2568');
  });

  test('watchInRange filters by period and kind, groups by day', () async {
    await seed();
    final repo = TransactionRepository(db);
    final dec = cycleFor(now, 1);

    final all = await repo.watchInRange(dec).first;
    expect(all.length, 3, reason: 'November row excluded');
    expect(all.first.tx.note, 'ข้าวมันไก่', reason: 'newest day first');
    expect(all.first.account?.name, 'เงินสด');

    final groups = groupByDay(all);
    expect(groups.map((g) => g.day), [
      DateTime(2026, 12, 3),
      DateTime(2026, 12, 1),
    ]);
    expect(groups.last.net.value, 4200000 - 4700);

    final expenses = await repo
        .watchInRange(dec, kind: EntryKind.expense)
        .first;
    expect(expenses.map((i) => i.tx.note), ['ข้าวมันไก่', 'BTS']);
  });

  Future<void> pumpList(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now),
        ],
        child: const MaterialApp(home: TransactionsScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Drift leaves a zero-length timer when streams are cancelled.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }

  String text(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key))).data!;

  testWidgets('groups this month by day with totals', (tester) async {
    await tester.runAsync(seed);
    await pumpList(tester);

    expect(text(tester, 'list-period'), 'ธ.ค. 2569');
    expect(find.text('3 รายการ'), findsOneWidget);
    expect(text(tester, 'list-income'), 'รับ ฿42,000');
    expect(text(tester, 'list-expense'), 'จ่าย ฿167');
    expect(find.text('วันนี้'), findsOneWidget);
    expect(find.text('อ. 1 ธ.ค.'), findsOneWidget);
    expect(find.text('ข้าวมันไก่'), findsOneWidget);
    expect(find.text('อาหาร · เงินสด'), findsOneWidget);
    expect(find.text('ลาเต้'), findsNothing, reason: 'November');

    await unmount(tester);
  });

  testWidgets('kind filter and month navigation', (tester) async {
    await tester.runAsync(seed);
    await pumpList(tester);

    await tester.tap(find.text('รายรับ'));
    await tester.pumpAndSettle();
    expect(find.text('1 รายการ'), findsOneWidget);
    expect(find.byKey(const Key('list-expense')), findsNothing);
    expect(find.text('ข้าวมันไก่'), findsNothing);

    await tester.tap(find.text('ทั้งหมด'));
    await tester.tap(find.byTooltip('เดือนก่อน'));
    await tester.pumpAndSettle();
    expect(text(tester, 'list-period'), 'พ.ย. 2569');
    expect(find.text('ลาเต้'), findsOneWidget);

    await tester.tap(find.byTooltip('เดือนก่อน'));
    await tester.pumpAndSettle();
    expect(find.text('ไม่มีรายการในเดือนนี้'), findsOneWidget);

    await unmount(tester);
  });
}
