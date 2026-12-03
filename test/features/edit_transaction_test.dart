import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:financial_wallet/core/money.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/db/providers.dart';
import 'package:financial_wallet/features/transactions/add_transaction_controller.dart';
import 'package:financial_wallet/features/transactions/add_transaction_screen.dart';
import 'package:financial_wallet/features/transactions/transaction_repository.dart';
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

  Future<String> seedCoffee() async {
    final account = await db.select(db.accounts).getSingle();
    final cat = (await db.select(db.categories).get()).firstWhere(
      (c) => c.name == 'กาแฟ',
    );
    return TransactionRepository(db).add(
      NewTransaction(
        kind: EntryKind.expense,
        amount: const Satang(6500),
        accountId: account.id,
        categoryId: cat.id,
        occurredOn: DateTime(2026, 12, 1),
        note: 'ลาเต้',
      ),
    );
  }

  Future<String> categoryId(String name) async =>
      (await db.select(db.categories).get())
          .firstWhere((c) => c.name == name)
          .id;

  test('amountTextOf', () {
    expect(amountTextOf(35000), '350');
    expect(amountTextOf(35050), '350.50');
    expect(amountTextOf(5), '0.05');
  });

  group('repository', () {
    test('update overwrites fields and queues sync', () async {
      final id = await seedCoffee();
      final repo = TransactionRepository(db);
      final before = (await repo.getById(id))!;
      await db.delete(db.outbox).go();

      await repo.update(
        id,
        NewTransaction(
          kind: EntryKind.expense,
          amount: const Satang(12000),
          accountId: before.accountId,
          categoryId: await categoryId('อาหาร'),
          occurredOn: DateTime(2026, 12, 2, 15),
          note: '  ข้าว  ',
        ),
      );

      final after = (await repo.getById(id))!;
      expect(after.amount, 12000);
      expect(after.note, 'ข้าว');
      expect(after.occurredOn, DateTime(2026, 12, 2), reason: 'time stripped');
      expect(after.createdAt, before.createdAt);
      expect((await db.select(db.outbox).get()).single.rowId, id);
    });

    test('update of a missing id throws', () async {
      await seedCoffee();
      final tx = (await db.select(db.transactions).getSingle());
      expect(
        TransactionRepository(db).update(
          'nope',
          NewTransaction(
            kind: tx.kind,
            amount: const Satang(1),
            accountId: tx.accountId,
            categoryId: tx.categoryId,
            occurredOn: tx.occurredOn,
          ),
        ),
        throwsStateError,
      );
    });

    test('delete is soft, hides the row, and restore brings it back', () async {
      final id = await seedCoffee();
      final repo = TransactionRepository(db);
      await db.delete(db.outbox).go();

      await repo.delete(id);
      expect(await repo.getById(id), isNull);
      expect(
        (await db.select(db.transactions).getSingle()).deletedAt,
        isNotNull,
      );
      expect(await repo.watchRecent().first, isEmpty);

      await repo.restore(id);
      expect(await repo.getById(id), isNotNull);
      expect((await db.select(db.outbox).get()).length, 2);
    });
  });

  group('screen', () {
    /// Pushes the edit screen from a host page so pop and snackbars work.
    Future<void> pumpEdit(WidgetTester tester, String id) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AddTransactionScreen(editId: id),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    Future<void> unmount(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(Duration.zero);
    }

    String fieldText(WidgetTester tester, String key) => tester
        .widget<EditableText>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(EditableText),
          ),
        )
        .controller
        .text;

    testWidgets('prefills and saves changes', (tester) async {
      final id = (await tester.runAsync(seedCoffee))!;
      await pumpEdit(tester, id);

      expect(find.text('แก้ไขรายการ'), findsOneWidget);
      expect(fieldText(tester, 'amount'), '65');
      expect(fieldText(tester, 'note'), 'ลาเต้');
      final save = find.widgetWithText(FilledButton, 'บันทึกการแก้ไข');
      expect(
        tester.widget<FilledButton>(save).onPressed,
        isNotNull,
        reason: 'category already selected',
      );

      await tester.enterText(find.byKey(const Key('amount')), '80.25');
      await tester.tap(find.text('อาหาร'));
      await tester.pump();
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(find.text('open'), findsOneWidget, reason: 'popped');
      final row = (await tester.runAsync(
        () => db.select(db.transactions).getSingle(),
      ))!;
      expect(row.amount, 8025);
      expect(
        row.categoryId,
        (await tester.runAsync(() => categoryId('อาหาร')))!,
      );
      expect(row.note, 'ลาเต้');

      await unmount(tester);
    });

    testWidgets('delete asks first, then undo restores', (tester) async {
      final id = (await tester.runAsync(seedCoffee))!;
      await pumpEdit(tester, id);

      await tester.tap(find.byTooltip('ลบรายการ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ยกเลิก'));
      await tester.pumpAndSettle();
      expect(
        find.text('แก้ไขรายการ'),
        findsOneWidget,
        reason: 'cancel keeps screen',
      );

      await tester.tap(find.byTooltip('ลบรายการ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ลบ'));
      await tester.pumpAndSettle();

      expect(find.text('open'), findsOneWidget);
      expect(find.text('ลบรายการแล้ว'), findsOneWidget);
      var row = (await tester.runAsync(
        () => db.select(db.transactions).getSingle(),
      ))!;
      expect(row.deletedAt, isNotNull);

      await tester.tap(find.text('เลิกทำ'));
      await tester.pumpAndSettle();
      row = (await tester.runAsync(
        () => db.select(db.transactions).getSingle(),
      ))!;
      expect(row.deletedAt, isNull);

      await unmount(tester);
    });

    testWidgets('missing id shows not found', (tester) async {
      await pumpEdit(tester, 'nope');
      expect(find.text('ไม่พบรายการนี้'), findsOneWidget);
      await unmount(tester);
    });
  });
}
