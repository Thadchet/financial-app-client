import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:financial_wallet/app.dart';
import 'package:financial_wallet/core/clock.dart';
import 'package:financial_wallet/core/date_th.dart';
import 'package:financial_wallet/core/money.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/db/providers.dart';
import 'package:financial_wallet/features/reports/insight.dart';
import 'package:financial_wallet/features/reports/report_period.dart';
import 'package:financial_wallet/features/reports/report_repository.dart';
import 'package:financial_wallet/features/transactions/transaction_repository.dart';
import 'package:financial_wallet/l10n/strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await initializeDateFormatting('th_TH');
  });
  tearDown(() => S.current = S.th);

  group('dates', () {
    final d = DateTime(2026, 12, 2, 9, 5);
    final now = DateTime(2026, 12, 3, 12);

    test('Thai uses Buddhist year and Thai months', () {
      expect(monthYearTh(d), 'ธันวาคม 2569');
      expect(dayMonthYearTh(d), '2 ธ.ค. 2569');
      expect(dayHeaderTh(d, now: now), 'เมื่อวาน');
      expect(timeTh(d), '09:05 น.');
    });

    test('English uses Gregorian year and English months', () {
      S.current = S.en;
      expect(monthYearTh(d), 'December 2026');
      expect(dayMonthYearTh(d), '2 Dec 2026');
      expect(dayHeaderTh(d, now: now), 'Yesterday');
      expect(dayHeaderTh(DateTime(2026, 12, 1), now: now), 'Tue 1 Dec');
      expect(timeTh(d), '09:05');
      expect(lastSeenTh(d, now: now), 'Yesterday 09:05');
    });
  });

  test('insight reads naturally in both languages', () {
    final period = ReportPeriod.containing(
      ReportKind.month,
      DateTime(2026, 12, 3),
      1,
    );
    String? build() => buildInsight(
      period: period,
      isCurrent: true,
      current: const CycleTotals(income: Satang(0), expense: Satang(9400)),
      previous: const CycleTotals(income: Satang(0), expense: Satang(10000)),
      top: const CategorySpend(
        name: 'อาหาร',
        color: 0xFFC2410C,
        total: Satang(5000),
      ),
    );
    expect(build(), 'เดือนนี้ใช้จ่ายน้อยกว่าเดือนก่อน 6% — หมวดอาหารสูงสุด');
    S.current = S.en;
    expect(
      build(),
      'This month you spent 6% less than last month — อาหาร was highest',
    );
  });

  test('reset keeps the language choice', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.writeKv(KvKeys.language, 'en');
    await db.writeKv(KvKeys.displayName, 'Alex');
    await db.resetAll();
    expect(await db.readKv(KvKeys.language), 'en');
    expect(await db.readKv(KvKeys.displayName), isNull);
  });

  testWidgets('switching to English in My account relabels the app', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      await db.writeKv(KvKeys.signInMode, 'guest');
      await db.writeKv(KvKeys.setupDone, '1');
      await db.writeKv(KvKeys.language, 'th');
    });
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 3, 9)),
        ],
        child: const WalletApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('เพิ่มเติม'));
    await tester.pumpAndSettle();
    expect(find.text('บัญชีของฉัน'), findsOneWidget);

    await tester.tap(find.byKey(const Key('account-language')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('language-en')));
    await tester.pumpAndSettle();

    expect(await tester.runAsync(() => db.readKv(KvKeys.language)), 'en');
    expect(find.text('My account'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
    await tester.runAsync(db.close);
  });
}
