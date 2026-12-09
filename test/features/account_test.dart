import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:financial_wallet/core/clock.dart';
import 'package:financial_wallet/core/money.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/db/providers.dart';
import 'package:financial_wallet/features/auth/auth_service.dart';
import 'package:financial_wallet/features/auth/onboarding.dart';
import 'package:financial_wallet/features/transactions/transaction_repository.dart';
import 'package:financial_wallet/router/router.dart';
import 'package:financial_wallet/sync/sync_backend.dart';
import 'package:financial_wallet/sync/sync_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../sync/fake_backend.dart';

class _FakeAuth implements AuthService {
  int signOuts = 0;
  int revokes = 0;
  bool cancelRevoke = false;

  @override
  Future<AuthAccount?> signInWithGoogle() async => null;

  @override
  Future<AuthAccount?> signInWithApple() async => null;

  @override
  Future<bool> revokeApple() async {
    if (cancelRevoke) return false;
    revokes++;
    return true;
  }

  @override
  Future<void> signOut() async => signOuts++;
}

void main() {
  late AppDatabase db;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    EditableText.debugDeterministicCursor = true;
    await initializeDateFormatting('th_TH');
  });
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> signedIn(String mode, {String? name, String? email}) async {
    await db.writeKv(KvKeys.signInMode, mode);
    await db.writeKv(KvKeys.setupDone, '1');
    if (name != null) await db.writeKv(KvKeys.displayName, name);
    if (email != null) await db.writeKv(KvKeys.email, email);
  }

  Future<void> addTx() async {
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

  /// Opens the app on the account tab.
  Future<void> pumpAccount(
    WidgetTester tester, {
    AuthService? auth,
    SyncBackend? backend,
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 3, 9)),
          if (auth != null) authServiceProvider.overrideWithValue(auth),
          if (backend != null) syncBackendProvider.overrideWithValue(backend),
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
    await tester.tap(find.text('เพิ่มเติม'));
    await tester.pumpAndSettle();
    expect(find.text('บัญชีของฉัน'), findsOneWidget);
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }

  Future<void> tapRow(WidgetTester tester, String label) async {
    final row = find.text(label);
    await tester.scrollUntilVisible(row, 200);
    // Push it clear of the floating tab bar.
    await tester.drag(find.byType(ListView), const Offset(0, -150));
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  /// Lets background sync (timers + database work) run to completion.
  Future<void> settleSync(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pumpAndSettle();
  }

  Future<String?> kv(WidgetTester tester, String key) =>
      tester.runAsync<String?>(() => db.readKv(key));

  testWidgets('Google user sees profile, pending sync and sign out', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await signedIn('google', name: 'มานี', email: 'manee@example.com');
      await db.delete(db.outbox).go();
      await addTx();
    });
    final auth = _FakeAuth();
    await pumpAccount(tester, auth: auth);

    expect(find.text('มานี'), findsOneWidget);
    expect(find.text('manee@example.com'), findsOneWidget);
    expect(find.text('เชื่อมต่อกับ Google'), findsOneWidget);
    expect(find.text('รอซิงก์ 1 รายการ'), findsOneWidget);
    expect(find.text('อุปกรณ์ที่เข้าสู่ระบบ'), findsOneWidget);

    await tapRow(tester, 'ออกจากระบบ');
    expect(find.textContaining('1 รายการที่ยังไม่ได้ซิงก์'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'ออกจากระบบ'));
    await tester.pumpAndSettle();

    expect(find.text('ดำเนินการต่อด้วย Google'), findsOneWidget, reason: 'A1');
    expect(auth.signOuts, 1, reason: 'Google session forgotten');
    expect(await kv(tester, KvKeys.signInMode), isNull);
    expect(await kv(tester, KvKeys.email), isNull);
    final txs = await tester.runAsync(() => db.select(db.transactions).get());
    expect(txs, isEmpty);
    final cats = await tester.runAsync(() => db.select(db.categories).get());
    expect(cats, hasLength(10), reason: 'defaults re-seeded');

    await unmount(tester);
  });

  testWidgets('guest renames and changes cycle day', (tester) async {
    await tester.runAsync(() => signedIn('guest'));
    await pumpAccount(tester);

    expect(find.text('ใช้งานแบบไม่ล็อกอิน'), findsOneWidget);
    expect(find.text('ข้อมูลเก็บในเครื่องนี้เท่านั้น'), findsOneWidget);
    expect(find.text('อุปกรณ์ที่เข้าสู่ระบบ'), findsNothing);
    expect(find.text('ตั้งชื่อของคุณ'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('ลบข้อมูลทั้งหมด'), 200);
    expect(find.text('ออกจากระบบ'), findsNothing);
    expect(find.text('เข้าสู่ระบบ'), findsNWidgets(2));
    await tester.scrollUntilVisible(find.text('ตั้งชื่อของคุณ'), -200);

    await tester.tap(find.byKey(const Key('account-profile')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('account-name')), ' สมชาย ');
    await tester.tap(find.text('บันทึก'));
    await tester.pumpAndSettle();
    expect(find.text('สมชาย'), findsOneWidget);
    expect(await kv(tester, KvKeys.displayName), 'สมชาย');

    expect(find.text('วันที่ 1'), findsOneWidget);
    await tester.tap(find.byKey(const Key('account-cycle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cycle-day-25')));
    await tester.pumpAndSettle();
    expect(find.text('วันที่ 25'), findsOneWidget);
    expect(await kv(tester, KvKeys.cycleStartDay), '25');

    await unmount(tester);
  });

  testWidgets('delete all needs two confirmations', (tester) async {
    await tester.runAsync(() async {
      await signedIn('guest', name: 'สมชาย');
      await addTx();
    });
    await pumpAccount(tester);

    await tapRow(tester, 'ลบข้อมูลทั้งหมด');
    await tester.tap(find.text('ดำเนินการต่อ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ยกเลิก'));
    await tester.pumpAndSettle();
    expect(find.text('ลบข้อมูลทั้งหมด'), findsOneWidget, reason: 'cancelled');
    expect(await kv(tester, KvKeys.displayName), 'สมชาย');

    await tapRow(tester, 'ลบข้อมูลทั้งหมด');
    await tester.tap(find.text('ดำเนินการต่อ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ลบทั้งหมด'));
    await tester.pumpAndSettle();

    expect(find.text('ดำเนินการต่อด้วย Google'), findsOneWidget, reason: 'A1');
    expect(await kv(tester, KvKeys.displayName), isNull);
    final txs = await tester.runAsync(() => db.select(db.transactions).get());
    expect(txs, isEmpty);

    await unmount(tester);
  });

  testWidgets('categories row opens the categories screen', (tester) async {
    await tester.runAsync(() => signedIn('guest'));
    await pumpAccount(tester);
    await tapRow(tester, 'หมวดหมู่');
    expect(find.text('รายจ่าย (7)'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Google user syncs on open, on demand, and shows failures', (
    tester,
  ) async {
    final server = FakeServer();
    final backend = server.client('u1');
    await tester.runAsync(() async {
      await signedIn('google', name: 'มานี', email: 'manee@example.com');
      await addTx();
    });
    await pumpAccount(tester, backend: backend);
    await settleSync(tester);

    expect(find.textContaining('ซิงก์ล่าสุด'), findsOneWidget);
    expect(server.rowsOf(SyncTable.transactions), hasLength(1));

    backend.failNext = Exception('offline');
    await tester.tap(find.text('ซิงก์ตอนนี้'));
    await settleSync(tester);
    expect(find.text('ซิงก์ไม่สำเร็จ จะลองใหม่อัตโนมัติ'), findsOneWidget);
    expect(
      find.text('ซิงก์ไม่สำเร็จ ตรวจสอบอินเทอร์เน็ตแล้วลองอีกครั้ง'),
      findsOneWidget,
    );

    await tester.tap(find.text('ลองอีกครั้ง'));
    await settleSync(tester);
    expect(find.textContaining('ซิงก์ล่าสุด'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('deleting a Google account deletes it on the server', (
    tester,
  ) async {
    final server = FakeServer();
    final backend = server.client('u1');
    final ipad = server.client('u1');
    await tester.runAsync(() async {
      await signedIn('google', name: 'มานี');
      await addTx();
    });
    await pumpAccount(tester, backend: backend);
    await settleSync(tester);
    expect(server.rowsOf(SyncTable.transactions), hasLength(1));

    // Offline: nothing is deleted anywhere.
    backend.failNext = Exception('offline');
    await tapRow(tester, 'ลบบัญชีและข้อมูลทั้งหมด');
    await tester.tap(find.text('ดำเนินการต่อ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ลบทั้งหมด'));
    await settleSync(tester);
    expect(
      find.textContaining('ลบข้อมูลบนเซิร์ฟเวอร์ไม่สำเร็จ'),
      findsOneWidget,
    );
    expect(server.rowsOf(SyncTable.transactions), hasLength(1));
    expect(await kv(tester, KvKeys.signInMode), 'google');

    await tapRow(tester, 'ลบบัญชีและข้อมูลทั้งหมด');
    await tester.tap(find.text('ดำเนินการต่อ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ลบทั้งหมด'));
    await settleSync(tester);
    expect(find.text('ดำเนินการต่อด้วย Google'), findsOneWidget, reason: 'A1');
    expect(
      server.rowsOf(SyncTable.transactions, includeDeleted: true),
      isEmpty,
    );
    expect(ipad.userId, isNull, reason: 'other devices signed out');

    await unmount(tester);
  });

  testWidgets('deleting an Apple account revokes Apple tokens first', (
    tester,
  ) async {
    final server = FakeServer();
    final backend = server.client('u1');
    final auth = _FakeAuth()..cancelRevoke = true;
    await tester.runAsync(() async {
      await signedIn('apple', name: 'มานี');
      await addTx();
    });
    await pumpAccount(tester, auth: auth, backend: backend);
    await settleSync(tester);
    expect(find.text('เชื่อมต่อกับ Apple'), findsOneWidget);

    Future<void> deleteAll() async {
      await tapRow(tester, 'ลบบัญชีและข้อมูลทั้งหมด');
      await tester.tap(find.text('ดำเนินการต่อ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ลบทั้งหมด'));
      await settleSync(tester);
    }

    // Closing Apple's sheet keeps everything.
    await deleteAll();
    expect(server.rowsOf(SyncTable.transactions), hasLength(1));
    expect(await kv(tester, KvKeys.signInMode), 'apple');

    auth.cancelRevoke = false;
    await deleteAll();
    expect(auth.revokes, 1);
    expect(
      server.rowsOf(SyncTable.transactions, includeDeleted: true),
      isEmpty,
    );
    expect(find.text('ดำเนินการต่อด้วย Apple'), findsOneWidget, reason: 'A1');

    await unmount(tester);
  });
}
