import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/db/providers.dart';
import 'package:financial_wallet/features/transactions/add_transaction_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  late AppDatabase db;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    // The amount field autofocuses; a blinking cursor never lets
    // pumpAndSettle finish.
    EditableText.debugDeterministicCursor = true;
    await initializeDateFormatting('th_TH');
  });
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: AddTransactionScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Drift schedules a zero-length timer when stream queries are cancelled.
  /// Call at the end of each test (addTearDown runs too late) so the binding
  /// sees no pending timers.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }

  FilledButton saveButton(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton));

  testWidgets('save stays disabled until amount and category are set', (
    tester,
  ) async {
    await pumpScreen(tester);
    expect(find.text('อาหาร'), findsOneWidget);
    expect(find.text('เงินสด'), findsOneWidget, reason: 'default account');
    expect(saveButton(tester).onPressed, isNull);

    await tester.enterText(find.byKey(const Key('amount')), '350');
    await tester.pump();
    expect(saveButton(tester).onPressed, isNull, reason: 'no category yet');

    await tester.tap(find.text('อาหาร'));
    await tester.pump();
    expect(saveButton(tester).onPressed, isNotNull);

    await tester.tap(find.text('รายรับ'));
    await tester.pumpAndSettle();
    expect(find.text('เงินเดือน'), findsOneWidget);
    expect(
      saveButton(tester).onPressed,
      isNull,
      reason: 'switching kind clears category',
    );

    await unmount(tester);
  });

  testWidgets('saving writes the transaction', (tester) async {
    await pumpScreen(tester);

    await tester.enterText(find.byKey(const Key('amount')), '1250.5');
    await tester.tap(find.text('กาแฟ'));
    await tester.enterText(find.byKey(const Key('note')), 'ลาเต้');
    await tester.pump();
    await tester.tap(find.text('บันทึกรายการ'));
    await tester.pumpAndSettle();

    final rows = await db.select(db.transactions).get();
    expect(rows.single.amount, 125050);
    expect(rows.single.kind, EntryKind.expense);
    expect(rows.single.note, 'ลาเต้');

    await unmount(tester);
  });

  testWidgets('amount field rejects invalid input', (tester) async {
    await pumpScreen(tester);
    final field = find.byKey(const Key('amount'));

    await tester.enterText(field, '12.345');
    await tester.pump();
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).first)
          .controller
          .text,
      '',
    );

    await tester.enterText(field, '12.34');
    await tester.pump();
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).first)
          .controller
          .text,
      '12.34',
    );

    await unmount(tester);
  });
}
