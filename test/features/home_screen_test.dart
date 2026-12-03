import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:financial_wallet/core/clock.dart';
import 'package:financial_wallet/core/money.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/db/providers.dart';
import 'package:financial_wallet/features/home/home_screen.dart';
import 'package:financial_wallet/features/transactions/transaction_repository.dart';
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

  Future<void> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Drift leaves a zero-length timer when streams are cancelled.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }

  Future<void> add(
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
        occurredOn: now,
        note: note,
      ),
    );
  }

  testWidgets('empty state', (tester) async {
    await tester.runAsync(() async {}); // let the DB open
    await pumpHome(tester);

    expect(find.text('ธันวาคม 2569'), findsOneWidget);
    expect(find.text('สวัสดี'), findsOneWidget);
    expect(find.byKey(const Key('net')), findsOneWidget);
    expect(find.text('฿0.00'), findsOneWidget);
    expect(find.text('ยังไม่มีรายการในรอบนี้'), findsOneWidget);
    expect(find.text('เหลือ 29 วัน'), findsOneWidget);
    expect(find.textContaining('ยังไม่มีรายการ\n'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('shows cycle totals and recent rows', (tester) async {
    await tester.runAsync(() async {
      await add(EntryKind.income, 4200000, 'เงินเดือน');
      await add(EntryKind.expense, 12000, 'อาหาร', note: 'อาหารกลางวัน');
      await db.writeKv(KvKeys.displayName, 'บอส');
    });
    await pumpHome(tester);

    expect(find.text('สวัสดี, บอส'), findsOneWidget);
    expect(find.text('฿41,880.00'), findsOneWidget);
    expect(find.text('฿42,000'), findsOneWidget);
    expect(find.text('฿120'), findsOneWidget);
    expect(find.text('ใช้ไปแล้ว 0% ของรายรับ'), findsOneWidget);
    expect(find.text('อาหารกลางวัน'), findsOneWidget);
    expect(find.text('-฿120'), findsOneWidget);
    expect(find.text('+฿42,000'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('custom cycle start day changes the header', (tester) async {
    await tester.runAsync(() => db.writeKv(KvKeys.cycleStartDay, '25'));
    await pumpHome(tester);

    expect(find.text('25 พ.ย. – 24 ธ.ค.'), findsOneWidget);
    expect(find.text('เหลือ 22 วัน'), findsOneWidget);

    await unmount(tester);
  });
}
