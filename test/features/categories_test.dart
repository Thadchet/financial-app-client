import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:financial_wallet/core/clock.dart';
import 'package:financial_wallet/core/money.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/db/providers.dart';
import 'package:financial_wallet/features/categories/categories_screen.dart';
import 'package:financial_wallet/features/categories/category_repository.dart';
import 'package:financial_wallet/features/transactions/add_transaction_screen.dart';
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
    EditableText.debugDeterministicCursor = true;
    await initializeDateFormatting('th_TH');
  });
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<CategoryRow> cat(String name) async =>
      (await db.select(db.categories).get()).firstWhere((c) => c.name == name);

  Future<void> spend(String category, DateTime day) async {
    final account = await db.select(db.accounts).getSingle();
    await TransactionRepository(db).add(
      NewTransaction(
        kind: EntryKind.expense,
        amount: const Satang(1000),
        accountId: account.id,
        categoryId: (await cat(category)).id,
        occurredOn: day,
      ),
    );
  }

  group('repository', () {
    test('add appends at the end of its kind and queues sync', () async {
      final repo = CategoryRepository(db);
      await db.delete(db.outbox).go();
      final id = await repo.add(
        const CategoryDraft(
          kind: EntryKind.expense,
          name: '  ค่าเลี้ยงแมว ',
          icon: 'cat',
          color: 0xFF16725E,
        ),
      );
      final list = await repo.watchByKind(EntryKind.expense).first;
      expect(list.last.id, id);
      expect(list.last.name, 'ค่าเลี้ยงแมว');
      expect(list.last.sort, 7);
      expect((await db.select(db.outbox).get()).single.rowId, id);
    });

    test('validateName', () async {
      final repo = CategoryRepository(db);
      final food = await cat('อาหาร');
      expect(
        await repo.validateName(EntryKind.expense, '   '),
        CategoryNameError.empty,
      );
      expect(
        await repo.validateName(EntryKind.expense, 'ก' * 31),
        CategoryNameError.tooLong,
      );
      expect(
        await repo.validateName(EntryKind.expense, ' อาหาร'),
        CategoryNameError.duplicate,
      );
      expect(
        await repo.validateName(EntryKind.expense, 'อาหาร', exceptId: food.id),
        isNull,
        reason: 'renaming to itself',
      );
      expect(
        await repo.validateName(EntryKind.income, 'อาหาร'),
        isNull,
        reason: 'other kind',
      );
      await repo.archive(food.id);
      expect(
        await repo.validateName(EntryKind.expense, 'อาหาร'),
        isNull,
        reason: 'archived names are free',
      );
    });

    test('archive hides from pickers and counts; unarchive restores', () async {
      final repo = CategoryRepository(db);
      final food = await cat('อาหาร');
      await repo.archive(food.id);
      expect(
        (await repo.watchByKind(EntryKind.expense).first).map((c) => c.name),
        isNot(contains('อาหาร')),
      );
      expect(await repo.watchCountsByKind().first, {
        EntryKind.expense: 6,
        EntryKind.income: 3,
      });
      await repo.unarchive(food.id);
      expect((await repo.watchCountsByKind().first)[EntryKind.expense], 7);
    });

    test('reorder stores the new order', () async {
      final repo = CategoryRepository(db);
      final ids = [
        for (final c in await repo.watchByKind(EntryKind.income).first) c.id,
      ];
      await repo.reorder(ids.reversed.toList());
      final after = await repo.watchByKind(EntryKind.income).first;
      expect(after.map((c) => c.name), ['รายได้อื่น', 'โบนัส', 'เงินเดือน']);
    });

    test('update changes name, icon and color', () async {
      final repo = CategoryRepository(db);
      final coffee = await cat('กาแฟ');
      await repo.update(
        coffee.id,
        name: 'ชา กาแฟ',
        icon: 'beer',
        color: 0xFF1D4ED8,
      );
      final c = (await db.select(db.categories).get()).firstWhere(
        (c) => c.id == coffee.id,
      );
      expect((c.name, c.icon, c.color), ('ชา กาแฟ', 'beer', 0xFF1D4ED8));
    });
  });

  group('screen', () {
    Future<void> pump(WidgetTester tester, Widget home) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => now),
          ],
          child: MaterialApp(home: home),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> unmount(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(Duration.zero);
    }

    testWidgets('lists categories with counts', (tester) async {
      await tester.runAsync(() => spend('อาหาร', DateTime(2026, 12, 2)));
      await pump(tester, const CategoriesScreen());

      expect(find.text('รายจ่าย (7)'), findsOneWidget);
      expect(find.text('รายรับ (3)'), findsOneWidget);
      expect(find.textContaining('รายการเดือนนี้'), findsNothing);
      expect(find.text('กาแฟ'), findsOneWidget);

      await tester.tap(find.text('รายรับ (3)'));
      await tester.pumpAndSettle();
      expect(find.text('เงินเดือน'), findsOneWidget);
      expect(find.text('อาหาร'), findsNothing);

      await unmount(tester);
    });

    testWidgets('creates a category, rejecting duplicates', (tester) async {
      await pump(tester, const CategoriesScreen());

      await tester.tap(find.byTooltip('เพิ่มหมวดหมู่'));
      await tester.pumpAndSettle();
      expect(find.text('หมวดหมู่ใหม่'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('category-name')), 'อาหาร');
      await tester.tap(find.text('สร้างหมวดหมู่'));
      await tester.pumpAndSettle();
      expect(find.text('มีหมวดชื่อนี้อยู่แล้ว'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('category-name')),
        'ค่าเลี้ยงแมว',
      );
      await tester.tap(find.byKey(const Key('icon-dumbbell')));
      await tester.tap(find.byKey(const Key('color-ff1d4ed8')));
      await tester.tap(find.text('สร้างหมวดหมู่'));
      await tester.pumpAndSettle();

      expect(find.text('หมวดหมู่ใหม่'), findsNothing);
      expect(find.text('รายจ่าย (8)'), findsOneWidget);
      final created = (await tester.runAsync(() => cat('ค่าเลี้ยงแมว')))!;
      expect((created.icon, created.color), ('dumbbell', 0xFF1D4ED8));

      await unmount(tester);
    });

    testWidgets('picks a custom color by hex', (tester) async {
      await pump(tester, const CategoriesScreen());

      await tester.tap(find.byTooltip('เพิ่มหมวดหมู่'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('category-name')),
        'สัตว์เลี้ยง',
      );
      await tester.tap(find.byKey(const Key('color-custom')));
      await tester.pumpAndSettle();
      expect(find.text('เลือกสี'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('color-hex')), '0EA5E9');
      await tester.pump();
      await tester.tap(find.text('ใช้สีนี้'));
      await tester.pumpAndSettle();
      expect(find.text('เลือกสี'), findsNothing);

      await tester.tap(find.text('สร้างหมวดหมู่'));
      await tester.pumpAndSettle();
      final created = (await tester.runAsync(() => cat('สัตว์เลี้ยง')))!;
      expect(created.color, 0xFF0EA5E9);

      await unmount(tester);
    });

    testWidgets('dragging the hue slider changes the color', (tester) async {
      await pump(tester, const CategoriesScreen());

      await tester.tap(find.byTooltip('เพิ่มหมวดหมู่'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('color-custom')));
      await tester.pumpAndSettle();
      final before = tester
          .widget<TextField>(find.byKey(const Key('color-hex')))
          .controller!
          .text;
      await tester.tap(find.byKey(const Key('color-hue')));
      await tester.pump();
      final after = tester
          .widget<TextField>(find.byKey(const Key('color-hex')))
          .controller!
          .text;
      expect(after, isNot(before));

      await unmount(tester);
    });

    testWidgets('edit, delete and undo', (tester) async {
      await pump(tester, const CategoriesScreen());

      await tester.tap(find.text('กาแฟ'));
      await tester.pumpAndSettle();
      expect(find.text('แก้ไขหมวดหมู่'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('category-name')), 'ชา');
      await tester.tap(find.text('บันทึก'));
      await tester.pumpAndSettle();
      expect(find.text('ชา'), findsOneWidget);

      await tester.tap(find.text('ชา'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ลบหมวดหมู่'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ลบ'));
      await tester.pumpAndSettle();
      expect(find.text('รายจ่าย (6)'), findsOneWidget);
      expect(find.text('ลบหมวด ชา แล้ว'), findsOneWidget);

      await tester.tap(find.text('เลิกทำ'));
      await tester.pumpAndSettle();
      expect(find.text('รายจ่าย (7)'), findsOneWidget);
      expect(find.text('ชา'), findsOneWidget);

      await unmount(tester);
    });

    testWidgets('new category from the add screen gets selected', (
      tester,
    ) async {
      await pump(tester, const AddTransactionScreen());

      await tester.tap(find.text('เพิ่มหมวด'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('category-name')), 'ยิม');
      await tester.tap(find.text('สร้างหมวดหมู่'));
      await tester.pumpAndSettle();

      expect(find.text('ยิม'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('amount')), '500');
      await tester.pump();
      final save = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(save.onPressed, isNotNull, reason: 'new category selected');

      await unmount(tester);
    });
  });
}
