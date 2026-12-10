import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:financial_wallet/core/money.dart';
import 'package:financial_wallet/core/period.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/features/budgets/budget_progress.dart';
import 'package:financial_wallet/features/budgets/budget_repository.dart';
import 'package:financial_wallet/features/categories/category_repository.dart';
import 'package:financial_wallet/features/transactions/transaction_repository.dart';
import 'package:financial_wallet/core/clock.dart';
import 'package:financial_wallet/db/providers.dart';
import 'package:financial_wallet/features/auth/onboarding.dart';
import 'package:financial_wallet/router/router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  final dec = cycleFor(DateTime(2026, 12, 10), 1); // 1 Dec → 1 Jan, 31 days

  group('BudgetProgress', () {
    BudgetProgress p(int spentBaht, DateTime today, {int amountBaht = 3100}) =>
        BudgetProgress(
          amount: Satang.fromBaht(amountBaht),
          spent: Satang.fromBaht(spentBaht),
          cycle: dec,
          today: today,
        );

    test('levels at 80% and 100%', () {
      final d = DateTime(2026, 12, 10);
      expect(p(2479, d).level, BudgetLevel.ok);
      expect(p(2480, d).level, BudgetLevel.near);
      expect(p(3100, d).level, BudgetLevel.over);
    });

    test('pace, daily safe and forecast', () {
      final x = p(1500, DateTime(2026, 12, 10)); // day 10 of 31
      expect(x.daysPassed, 10);
      expect(x.daysLeft, 22);
      expect(x.elapsed, closeTo(10 / 31, 1e-9));
      expect(x.aheadOfPace, isTrue); // 48% vs 32%
      expect(x.dailySafe, Satang.fromBaht(72)); // ฿1,600 ÷ 22 = ฿72.72
      expect(x.forecast, Satang.fromBaht(4650));
      expect(x.runsOutOn, DateTime(2026, 12, 21)); // 150/day → day 21
    });

    test('on pace is not flagged; last day counts as passed', () {
      expect(p(1000, DateTime(2026, 12, 10)).aheadOfPace, isFalse);
      final last = p(3000, DateTime(2026, 12, 31));
      expect((last.elapsed, last.daysLeft), (1.0, 1));
      expect(last.runsOutOn, isNull);
    });

    test('nothing left means zero per day', () {
      expect(p(3200, DateTime(2026, 12, 10)).dailySafe, const Satang(0));
    });
  });

  group('BudgetRepository', () {
    late AppDatabase db;
    setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<CategoryRow> cat(String name) async =>
        (await db.select(db.categories).get()).firstWhere(
          (c) => c.name == name,
        );

    Future<void> spend(String category, int baht, DateTime day) async {
      final account = await db.select(db.accounts).getSingle();
      await TransactionRepository(db).add(
        NewTransaction(
          kind: EntryKind.expense,
          amount: Satang.fromBaht(baht),
          accountId: account.id,
          categoryId: (await cat(category)).id,
          occurredOn: day,
        ),
      );
    }

    test('lines carry spend per category and overall', () async {
      final repo = BudgetRepository(db);
      final food = await cat('อาหาร');
      await repo.set(food.id, Satang.fromBaht(8000));
      await repo.set(null, Satang.fromBaht(30000));
      await spend('อาหาร', 500, DateTime(2026, 12, 3));
      await spend('เดินทาง', 200, DateTime(2026, 12, 4));
      await spend('อาหาร', 999, DateTime(2026, 11, 30)); // previous cycle

      final lines = await repo.watchLines(dec).first;
      final byCat = {for (final l in lines) l.category?.name: l};
      expect(byCat['อาหาร']!.spent, Satang.fromBaht(500));
      expect(byCat[null]!.spent, Satang.fromBaht(700));
      expect(byCat[null]!.isTotal, isTrue);
    });

    test('set replaces the amount and queues sync; delete hides', () async {
      final repo = BudgetRepository(db);
      final food = await cat('อาหาร');
      await db.delete(db.outbox).go();
      final id = await repo.set(food.id, Satang.fromBaht(8000));
      expect(await repo.set(food.id, Satang.fromBaht(9000)), id);
      expect(
        (await repo.watchLines(dec).first).single.amount,
        Satang.fromBaht(9000),
      );
      expect((await db.select(db.outbox).get()).map((o) => o.entity).toSet(), {
        'budgets',
      });

      await repo.delete(id);
      expect(await repo.watchLines(dec).first, isEmpty);
      await repo.restore(id);
      expect(await repo.watchLines(dec).first, hasLength(1));
    });

    test('budgets of archived categories are left out', () async {
      final repo = BudgetRepository(db);
      final food = await cat('อาหาร');
      await repo.set(food.id, Satang.fromBaht(8000));
      await CategoryRepository(db).archive(food.id);
      expect(await repo.watchLines(dec).first, isEmpty);
    });

    test('average spend skips cycles before the first expense', () async {
      final repo = BudgetRepository(db);
      final food = await cat('อาหาร');
      expect(await repo.averageSpend(food.id, dec, 1), isNull);
      await spend('อาหาร', 3000, DateTime(2026, 11, 5));
      await spend('อาหาร', 1000, DateTime(2026, 10, 5));
      await spend('เดินทาง', 600, DateTime(2026, 11, 6));
      expect(await repo.averageSpend(food.id, dec, 1), Satang.fromBaht(2000));
      expect(await repo.averageSpend(null, dec, 1), Satang.fromBaht(2300));
    });
  });

  test('overview: headline and unbudgeted', () {
    final food = BudgetLine(
      id: 'a',
      amount: Satang.fromBaht(8000),
      spent: Satang.fromBaht(500),
    );
    final o = BudgetOverview(
      cycle: dec,
      total: null,
      categories: [food],
      allExpense: Satang.fromBaht(700),
    );
    expect(o.unbudgeted, Satang.fromBaht(200));
    expect(o.headline.amount, Satang.fromBaht(8000));
  });

  group('screens', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUpAll(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      EditableText.debugDeterministicCursor = true;
      await initializeDateFormatting('th_TH');
    });
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<void> pumpApp(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await db.writeKv(KvKeys.signInMode, 'guest');
        await db.writeKv(KvKeys.setupDone, '1');
        final account = await db.select(db.accounts).getSingle();
        final food = (await db.select(db.categories).get()).firstWhere(
          (c) => c.name == 'อาหาร',
        );
        await TransactionRepository(db).add(
          NewTransaction(
            kind: EntryKind.expense,
            amount: Satang.fromBaht(900),
            accountId: account.id,
            categoryId: food.id,
            occurredOn: DateTime(2026, 12, 2),
            note: 'ชาบู',
          ),
        );
      });
      container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 3, 9)),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Consumer(
            builder: (context, ref, _) =>
                ref.watch(onboardingStageProvider) != null
                ? MaterialApp.router(routerConfig: ref.watch(routerProvider))
                : const SizedBox(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> unmount(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(Duration.zero);
    }

    testWidgets('home → set a category budget → overview and detail', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(find.text('งบประมาณ'));
      await tester.pumpAndSettle();
      expect(find.text('ยังไม่ได้ตั้งงบ'), findsOneWidget);
      expect(find.textContaining('1–31 ธ.ค. 2569'), findsOneWidget);

      await tester.tap(find.text('ตั้งงบแรก'));
      await tester.pumpAndSettle();
      expect(find.text('งบรวมทั้งเดือน'), findsOneWidget);
      await tester.tap(find.byKey(const Key('budget-target')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('อาหาร').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('budget-amount')), '1000');
      await tester.tap(find.text('บันทึกงบประมาณ'));
      await tester.pumpAndSettle();

      expect(find.text('ยังไม่ได้ตั้งงบ'), findsNothing);
      expect(find.text('อาหารใช้ไปแล้ว 90%'), findsOneWidget);
      expect(find.text('เหลือ ฿100'), findsWidgets);

      await tester.tap(find.text('/ ฿1,000'));
      await tester.pumpAndSettle();
      expect(find.text('งบอาหาร'), findsOneWidget);
      expect(find.text('90%'), findsOneWidget);
      expect(find.text('ชาบู'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('budget-outlook'))).data,
        contains('จะเกินงบวันที่ 4 ธ.ค.'),
      );

      await unmount(tester);
    });

    testWidgets('editing an amount and deleting with undo', (tester) async {
      final food = (await tester.runAsync(
        () async => (await db.select(db.categories).get()).firstWhere(
          (c) => c.name == 'อาหาร',
        ),
      ))!;
      await tester.runAsync(
        () => BudgetRepository(db).set(food.id, Satang.fromBaht(5000)),
      );
      await pumpApp(tester);
      container.read(routerProvider).push(Routes.budgets);
      await tester.pumpAndSettle();

      await tester.tap(find.text('/ ฿5,000'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('แก้ไขงบ'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('budget-amount')), '2000');
      await tester.tap(find.text('บันทึกงบประมาณ'));
      await tester.pumpAndSettle();
      expect(find.text('฿900 / ฿2,000'), findsOneWidget);

      await tester.tap(find.byTooltip('แก้ไขงบ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ลบงบนี้'));
      await tester.pumpAndSettle();
      expect(find.text('ไม่พบงบนี้ อาจถูกลบไปแล้ว'), findsOneWidget);
      await tester.tap(find.text('เลิกทำ'));
      await tester.pumpAndSettle();
      expect(find.text('฿900 / ฿2,000'), findsOneWidget);

      await unmount(tester);
    });
  });
}
