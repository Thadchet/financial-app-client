import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:financial_wallet/core/clock.dart';
import 'package:financial_wallet/core/money.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/db/providers.dart';
import 'package:financial_wallet/features/accounts/account_repository.dart';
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
    EditableText.debugDeterministicCursor = true;
    await initializeDateFormatting('th_TH');
  });
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<AccountRow> account(String name) async =>
      (await db.select(db.accounts).get()).firstWhere((a) => a.name == name);

  group('repository', () {
    test('add appends, stores type icon and queues sync', () async {
      final repo = AccountRepository(db);
      await db.delete(db.outbox).go();
      final id = await repo.add(
        const AccountDraft(
          type: AccountType.credit,
          name: ' KTC Visa ',
          color: 0xFF1D4ED8,
          openingBalance: Satang(-845000),
        ),
      );
      final list = await repo.watchWithBalances().first;
      expect(list.map((a) => a.account.name), ['เงินสด', 'KTC Visa']);
      final card = list.last;
      expect(card.account.id, id);
      expect(card.account.icon, 'credit-card');
      expect(card.account.sort, 1);
      expect(accountBalanceLabel(card), 'ยอดค้าง ฿8,450');
      expect((await db.select(db.outbox).get()).single.rowId, id);
    });

    test('validateName', () async {
      final repo = AccountRepository(db);
      final cash = await account('เงินสด');
      expect(await repo.validateName('  '), AccountNameError.empty);
      expect(await repo.validateName('ก' * 31), AccountNameError.tooLong);
      expect(await repo.validateName(' เงินสด'), AccountNameError.duplicate);
      expect(await repo.validateName('เงินสด', exceptId: cash.id), isNull);
    });

    test('archive hides from the picker; reorder stores order', () async {
      final repo = AccountRepository(db);
      final bank = await repo.add(
        const AccountDraft(
          type: AccountType.bank,
          name: 'SCB',
          color: 0xFF6D28D9,
        ),
      );
      final cash = (await account('เงินสด')).id;
      await repo.reorder([bank, cash]);
      expect(
        (await repo.watchWithBalances().first).map((a) => a.account.name),
        ['SCB', 'เงินสด'],
      );
      expect(await repo.activeCount(), 2);
      await repo.archive(bank);
      expect(await repo.activeCount(), 1);
      expect(
        (await repo.watchWithBalances().first).map((a) => a.account.name),
        ['เงินสด'],
      );
    });
  });

  group('screens', () {
    late ProviderContainer container;

    Future<void> pumpApp(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await db.writeKv(KvKeys.signInMode, 'guest');
        await db.writeKv(KvKeys.setupDone, '1');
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

    Future<void> go(WidgetTester tester, String location) async {
      container.read(routerProvider).push(location);
      await tester.pumpAndSettle();
    }

    Future<void> unmount(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(Duration.zero);
    }

    testWidgets('adding a card from the picker selects it', (tester) async {
      await pumpApp(tester);
      await go(tester, Routes.addTransaction);

      await tester.tap(find.text('เงินสด'));
      await tester.pumpAndSettle();
      expect(find.text('จ่ายจากบัญชีไหน'), findsOneWidget);

      await tester.tap(find.text('เพิ่มบัญชี / บัตร / e-Wallet'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('account-type-credit')));
      await tester.pump();
      expect(find.text('ยอดค้างตอนนี้'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('account-name')), 'เงินสด');
      await tester.enterText(find.byKey(const Key('account-opening')), '8450');
      await tester.tap(find.widgetWithText(FilledButton, 'เพิ่มบัญชี'));
      await tester.pumpAndSettle();
      expect(find.text('มีบัญชีชื่อนี้อยู่แล้ว'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('account-name')), 'KTC Visa');
      await tester.tap(find.widgetWithText(FilledButton, 'เพิ่มบัญชี'));
      await tester.pumpAndSettle();

      expect(
        find.text('จ่ายจากบัญชีไหน'),
        findsNothing,
        reason: 'picker closed',
      );
      expect(find.text('KTC Visa'), findsOneWidget, reason: 'selected');
      final card = (await tester.runAsync(() => account('KTC Visa')))!;
      expect(card.type, AccountType.credit);
      expect(card.openingBalance, -845000);

      await unmount(tester);
    });

    testWidgets('a new account can use a custom color', (tester) async {
      await pumpApp(tester);
      await go(tester, Routes.addTransaction);

      await tester.tap(find.text('เงินสด'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('เพิ่มบัญชี / บัตร / e-Wallet'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('account-name')),
        'ออมทรัพย์',
      );

      final custom = find.byKey(const Key('account-color-custom'));
      await tester.ensureVisible(custom);
      await tester.pumpAndSettle();
      await tester.tap(custom);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('color-hex')), '0EA5E9');
      await tester.tap(find.text('ใช้สีนี้'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'เพิ่มบัญชี'));
      await tester.pumpAndSettle();
      final saved = (await tester.runAsync(() => account('ออมทรัพย์')))!;
      expect(saved.color, 0xFF0EA5E9);

      await unmount(tester);
    });

    testWidgets('manage: edit, last-account guard, delete and undo', (
      tester,
    ) async {
      await pumpApp(tester);
      await go(tester, Routes.addTransaction);
      await tester.tap(find.text('เงินสด'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('accounts-manage')));
      await tester.pumpAndSettle();
      expect(find.text('บัญชีและกระเป๋าเงิน'), findsOneWidget);
      expect(
        find.text('จ่ายจากบัญชีไหน'),
        findsNothing,
        reason: 'sheet closed',
      );
      expect(find.text('เงินสด · ฿0'), findsOneWidget);

      // The only account can't be removed.
      await tester.tap(find.text('เงินสด'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ลบบัญชี'));
      await tester.pumpAndSettle();
      expect(find.text('ลบบัญชีนี้ไม่ได้'), findsOneWidget);
      await tester.tap(find.text('ตกลง'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('account-name')), 'กระเป๋า');
      await tester.enterText(find.byKey(const Key('account-opening')), '500');
      await tester.tap(find.text('บันทึก'));
      await tester.pumpAndSettle();
      expect(find.text('กระเป๋า'), findsOneWidget);
      expect(find.text('฿500.00'), findsOneWidget, reason: 'total');

      await tester.tap(find.byTooltip('เพิ่มบัญชี'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('account-name')), 'SCB');
      await tester.tap(find.widgetWithText(FilledButton, 'เพิ่มบัญชี'));
      await tester.pumpAndSettle();
      expect(find.text('บัญชีธนาคาร · ฿0'), findsOneWidget);

      await tester.tap(find.text('SCB'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ลบบัญชี'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ลบ'));
      await tester.pumpAndSettle();
      expect(find.text('SCB'), findsNothing);
      await tester.tap(find.text('เลิกทำ'));
      await tester.pumpAndSettle();
      expect(find.text('SCB'), findsOneWidget);

      await unmount(tester);
    });

    testWidgets('editing an entry in a removed account keeps that account', (
      tester,
    ) async {
      final txId = await tester.runAsync(() async {
        final repo = AccountRepository(db);
        final bank = await repo.add(
          const AccountDraft(
            type: AccountType.bank,
            name: 'SCB',
            color: 0xFF6D28D9,
          ),
        );
        final cat = (await db.select(db.categories).get()).first;
        final id = await TransactionRepository(db).add(
          NewTransaction(
            kind: cat.kind,
            amount: const Satang(1000),
            accountId: bank,
            categoryId: cat.id,
            occurredOn: DateTime(2026, 12, 1),
          ),
        );
        await repo.archive(bank);
        return id;
      });
      await pumpApp(tester);
      await go(tester, Routes.editTransaction(txId!));

      expect(find.text('SCB'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('amount')), '25');
      await tester.tap(find.text('บันทึกการแก้ไข'));
      await tester.pumpAndSettle();

      final tx = await tester.runAsync(
        () => (db.select(
          db.transactions,
        )..where((t) => t.id.equals(txId))).getSingle(),
      );
      expect(tx!.amount, 2500);
      expect(tx.accountId, (await tester.runAsync(() => account('SCB')))!.id);

      await unmount(tester);
    });
  });
}
