import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:financial_wallet/core/clock.dart';
import 'package:financial_wallet/core/money.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/db/providers.dart';
import 'package:financial_wallet/features/reports/report_period.dart';
import 'package:financial_wallet/features/reports/report_repository.dart';
import 'package:financial_wallet/features/reports/reports_screen.dart';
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

  Future<void> add(
    DateTime day,
    EntryKind kind,
    int satang,
    String category,
  ) async {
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
      ),
    );
  }

  Future<void> seed() async {
    await add(
      DateTime(2026, 11, 10),
      EntryKind.expense,
      10000,
      'อาหาร',
    ); // previous month
    await add(DateTime(2026, 12, 1), EntryKind.income, 4200000, 'เงินเดือน');
    await add(DateTime(2026, 12, 1), EntryKind.expense, 6000, 'อาหาร');
    await add(DateTime(2026, 12, 2), EntryKind.expense, 3000, 'บิล');
  }

  group('ReportRepository', () {
    test('expense by category, largest first', () async {
      await seed();
      final p = ReportPeriod.containing(ReportKind.month, now, 1);
      final rows = await ReportRepository(db).watchExpenseByCategory(p).first;
      expect(rows.map((r) => (r.name, r.total.value)), [
        ('อาหาร', 6000),
        ('บิล', 3000),
      ]);
    });

    test('trend buckets each period', () async {
      await seed();
      final p = ReportPeriod.containing(ReportKind.month, now, 1);
      final trend = await ReportRepository(db).watchTrend(p.trailing(6)).first;
      expect(trend.length, 6);
      expect(trend[4].totals.expense.value, 10000);
      expect(trend[5].totals.income.value, 4200000);
      expect(trend[5].totals.expense.value, 9000);
      expect(trend.take(4).every((t) => t.totals.income.value == 0), isTrue);
    });
  });

  Future<void> pumpReports(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now),
        ],
        child: const MaterialApp(home: ReportsScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Drift leaves a zero-length timer when streams are cancelled.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }

  testWidgets('month report with data', (tester) async {
    await tester.runAsync(seed);
    await pumpReports(tester);

    expect(find.text('ธ.ค. 2569'), findsOneWidget);
    expect(find.text('฿42,000'), findsOneWidget);
    expect(
      find.text('฿90'),
      findsNWidgets(2),
      reason: 'summary + donut centre',
    );
    expect(tester.widget<Text>(find.byKey(const Key('saved'))).data, '100%');
    expect(find.text('อาหาร'), findsOneWidget);
    expect(find.text('67%'), findsOneWidget);
    expect(find.text('6 เดือนล่าสุด'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('insight'))).data,
      'เดือนนี้ใช้จ่ายน้อยกว่าเดือนก่อน 10% — หมวดอาหารสูงสุด',
    );

    await unmount(tester);
  });

  testWidgets('switching to week and empty state', (tester) async {
    await pumpReports(tester);
    expect(find.text('ยังไม่มีรายจ่ายในช่วงนี้'), findsOneWidget);
    expect(find.byKey(const Key('insight')), findsNothing);
    expect(tester.widget<Text>(find.byKey(const Key('saved'))).data, '—');

    await tester.tap(find.text('สัปดาห์'));
    await tester.pumpAndSettle();
    expect(find.text('30 พ.ย. – 6 ธ.ค.'), findsOneWidget);
    expect(find.text('6 สัปดาห์ล่าสุด'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('picking a previous month', (tester) async {
    await tester.runAsync(seed);
    await pumpReports(tester);

    await tester.tap(find.byKey(const Key('period-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('พ.ย. 2569'));
    await tester.pumpAndSettle();

    expect(find.text('พ.ย. 2569'), findsOneWidget);
    expect(find.text('฿100'), findsNWidgets(2));

    await unmount(tester);
  });
}
