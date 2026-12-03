import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:financial_wallet/core/clock.dart';
import 'package:financial_wallet/core/money.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/db/providers.dart';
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

void main() {
  late AppDatabase db;
  late FakeServer server;
  late FakeBackend backend;
  late ProviderContainer container;

  final now = DateTime(2026, 12, 3, 9);

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await initializeDateFormatting('th_TH');
  });
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    server = FakeServer();
    backend = server.client('u1');
  });
  tearDown(() => db.close());

  Future<void> signedInGoogle() async {
    await db.writeKv(KvKeys.signInMode, 'google');
    await db.writeKv(KvKeys.setupDone, '1');
    await db.writeKv(KvKeys.deviceId, 'this-phone');
  }

  /// Lets background sync (timers + database work) run to completion.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pumpAndSettle();
  }

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => now),
        syncBackendProvider.overrideWithValue(backend),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) {
            ref.listen(syncControllerProvider, (_, _) {});
            return ref.watch(onboardingStageProvider) != null
                ? MaterialApp.router(routerConfig: ref.watch(routerProvider))
                : const SizedBox();
          },
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> openDevices(WidgetTester tester) async {
    container.read(routerProvider).push(Routes.devices);
    await settle(tester);
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }

  testWidgets('lists this device first and signs another one out', (
    tester,
  ) async {
    await tester.runAsync(signedInGoogle);
    server
      ..addDevice(
        'ipad',
        'u1',
        name: 'iPad Air · iOS 26.1',
        lastSeen: now.subtract(const Duration(days: 1, hours: 1)),
      )
      ..addDevice('someone-else', 'u2', name: 'Pixel 9', lastSeen: now);
    await pumpApp(tester);
    await openDevices(tester);

    expect(find.text('อุปกรณ์ที่เข้าสู่ระบบ'), findsOneWidget);
    expect(find.text('เครื่องนี้'), findsOneWidget);
    expect(find.text('อุปกรณ์นี้'), findsOneWidget, reason: 'test fallback');
    expect(find.text('iPad Air · iOS 26.1'), findsOneWidget);
    expect(find.text('เมื่อวาน 08:00 น.'), findsOneWidget);
    expect(find.text('Pixel 9'), findsNothing, reason: 'other user');

    await tester.tap(find.widgetWithText(TextButton, 'ออกจากระบบ'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'ออกจากระบบ').last);
    await settle(tester);

    expect(find.text('iPad Air · iOS 26.1'), findsNothing);
    expect(find.text('ออกจากระบบ iPad Air · iOS 26.1 แล้ว'), findsOneWidget);
    expect(server.devices['ipad']!['revoked_at'], isNotNull);
    expect(find.text('ออกจากระบบอุปกรณ์อื่นทั้งหมด'), findsNothing);

    await unmount(tester);
  });

  testWidgets('signing out all others ends their sessions', (tester) async {
    await tester.runAsync(signedInGoogle);
    final ipad = server.client('u1');
    server
      ..addDevice('ipad', 'u1', name: 'iPad', lastSeen: now)
      ..addDevice('mac', 'u1', name: 'Mac', lastSeen: now);
    await pumpApp(tester);
    await openDevices(tester);

    await tester.tap(find.text('ออกจากระบบอุปกรณ์อื่นทั้งหมด'));
    await tester.pumpAndSettle();
    expect(find.textContaining('อุปกรณ์อื่น 2 เครื่อง'), findsOneWidget);
    await tester.tap(find.text('ออกจากระบบทั้งหมด'));
    await settle(tester);

    expect(find.text('iPad'), findsNothing);
    expect(find.text('Mac'), findsNothing);
    expect(ipad.userId, isNull, reason: 'session ended');
    expect(backend.userId, 'u1', reason: 'this device stays');

    await unmount(tester);
  });

  testWidgets('offline shows a retry', (tester) async {
    await tester.runAsync(signedInGoogle);
    await pumpApp(tester);
    backend.failNext = Exception('offline');
    await openDevices(tester);
    expect(find.textContaining('โหลดรายการอุปกรณ์ไม่ได้'), findsOneWidget);

    await tester.tap(find.text('ลองอีกครั้ง'));
    await settle(tester);
    expect(find.text('เครื่องนี้'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('a device signed out elsewhere pushes, then leaves', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await signedInGoogle();
      final account = await db.select(db.accounts).getSingle();
      final cat = (await db.select(db.categories).get()).first;
      await TransactionRepository(db).add(
        NewTransaction(
          kind: cat.kind,
          amount: const Satang(4500),
          accountId: account.id,
          categoryId: cat.id,
          occurredOn: DateTime(2026, 12, 2),
          note: 'ค้างอยู่',
        ),
      );
    });
    server.addDevice('this-phone', 'u1', name: 'old', lastSeen: now);
    server.devices['this-phone']!['revoked_at'] = '2026-12-03T01:00:00Z';

    await pumpApp(tester);

    expect(find.text('ดำเนินการต่อด้วย Google'), findsOneWidget, reason: 'A1');
    expect(
      server.rowsOf(SyncTable.transactions).single['note'],
      'ค้างอยู่',
      reason: 'pending change pushed before leaving',
    );
    expect(server.devices, isNot(contains('this-phone')));
    final txs = await tester.runAsync(() => db.select(db.transactions).get());
    expect(txs, isEmpty, reason: 'local data wiped');

    await unmount(tester);
  });

  testWidgets('an ended session sends the app back to A1', (tester) async {
    await tester.runAsync(signedInGoogle);
    backend.userId = null;
    await pumpApp(tester);
    expect(find.text('ดำเนินการต่อด้วย Google'), findsOneWidget);
    expect(await tester.runAsync(() => db.readKv(KvKeys.signInMode)), isNull);
    await unmount(tester);
  });
}
