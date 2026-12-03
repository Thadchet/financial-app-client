import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:financial_wallet/core/clock.dart';
import 'package:financial_wallet/core/money.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/db/providers.dart';
import 'package:financial_wallet/features/auth/onboarding.dart';
import 'package:financial_wallet/features/transactions/transaction_repository.dart';
import 'package:financial_wallet/router/router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  late AppDatabase db;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    // Typing into the name field starts a blinking cursor that would keep
    // pumpAndSettle from finishing.
    EditableText.debugDeterministicCursor = true;
    await initializeDateFormatting('th_TH');
  });
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> signedIn(
    String mode, {
    String? name,
    bool withLocalTx = false,
  }) async {
    await db.writeKv(KvKeys.signInMode, mode);
    if (name != null) await db.writeKv(KvKeys.displayName, name);
    if (withLocalTx) {
      final account = await db.select(db.accounts).getSingle();
      final cat = (await db.select(db.categories).get()).first;
      await TransactionRepository(db).add(
        NewTransaction(
          kind: cat.kind,
          amount: const Satang(1000),
          accountId: account.id,
          categoryId: cat.id,
          occurredOn: DateTime(2026, 12, 1),
        ),
      );
    }
  }

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 3, 9)),
        ],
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

  Future<String?> kv(WidgetTester tester, String key) =>
      tester.runAsync<String?>(() => db.readKv(key));

  testWidgets('guest fills setup and lands on home', (tester) async {
    await tester.runAsync(() => signedIn('guest'));
    await pumpApp(tester);

    expect(find.text('ยินดีต้อนรับ'), findsOneWidget);
    expect(find.text('วันที่ 1 ของเดือน'), findsOneWidget);
    expect(
      find.byKey(const Key('setup-merge')),
      findsNothing,
      reason: 'guests have nothing to merge',
    );

    await tester.enterText(find.byKey(const Key('setup-name')), 'สมชาย');
    await tester.pump();
    expect(find.text('ยินดีต้อนรับ, สมชาย'), findsOneWidget);
    expect(find.text('ส'), findsOneWidget, reason: 'avatar initial');

    await tester.tap(find.byKey(const Key('setup-cycle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cycle-day-25')));
    await tester.pumpAndSettle();
    expect(find.text('วันที่ 25 ของเดือน'), findsOneWidget);

    await tester.tap(find.text('เริ่มใช้งาน'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('net')), findsOneWidget, reason: 'home');
    expect(find.textContaining('สมชาย'), findsWidgets, reason: 'home greeting');
    expect(await kv(tester, KvKeys.displayName), 'สมชาย');
    expect(await kv(tester, KvKeys.cycleStartDay), '25');
    expect(await kv(tester, KvKeys.currency), 'THB');
    expect(await kv(tester, KvKeys.setupDone), '1');
    expect(await kv(tester, KvKeys.mergeLocalData), isNull);

    await unmount(tester);
  });

  testWidgets('skip keeps defaults', (tester) async {
    await tester.runAsync(() => signedIn('guest'));
    await pumpApp(tester);
    await tester.tap(find.text('ข้ามไปก่อน'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('net')), findsOneWidget);
    expect(await kv(tester, KvKeys.setupDone), '1');
    expect(await kv(tester, KvKeys.cycleStartDay), isNull);
    await unmount(tester);
  });

  testWidgets('Google user with local rows is asked about merging', (
    tester,
  ) async {
    await tester.runAsync(
      () => signedIn('google', name: 'มานี', withLocalTx: true),
    );
    await pumpApp(tester);

    expect(
      find.text('ยินดีต้อนรับ, มานี'),
      findsOneWidget,
      reason: 'name prefilled',
    );
    expect(find.text('พบ 1 รายการในเครื่องนี้'), findsOneWidget);

    await tester.tap(find.byKey(const Key('setup-merge')));
    await tester.pump();
    expect(
      find.text('รายการที่จดไว้ก่อนล็อกอินจะอยู่ในเครื่องนี้เท่านั้น'),
      findsOneWidget,
    );

    await tester.tap(find.text('เริ่มใช้งาน'));
    await tester.pumpAndSettle();
    expect(await kv(tester, KvKeys.mergeLocalData), '0');
    expect(await kv(tester, KvKeys.displayName), 'มานี');

    await unmount(tester);
  });

  testWidgets('Google user without local rows sees no merge card', (
    tester,
  ) async {
    await tester.runAsync(() => signedIn('google', name: 'มานี'));
    await pumpApp(tester);
    expect(find.byKey(const Key('setup-merge')), findsNothing);
    await unmount(tester);
  });
}
