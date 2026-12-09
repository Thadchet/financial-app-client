import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:financial_wallet/core/clock.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/db/providers.dart';
import 'package:financial_wallet/features/auth/auth_service.dart';
import 'package:financial_wallet/features/auth/onboarding.dart';
import 'package:financial_wallet/router/router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _FakeAuth implements AuthService {
  _FakeAuth(this.result);

  final AuthAccount? result;

  @override
  Future<AuthAccount?> signInWithGoogle() async => result;

  @override
  Future<AuthAccount?> signInWithApple() async => result;

  @override
  Future<bool> revokeApple() async => true;

  @override
  Future<void> signOut() async {}
}

void main() {
  late AppDatabase db;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await initializeDateFormatting('th_TH');
  });
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('onboardingRedirect', () {
    expect(
      onboardingRedirect(null, Routes.home),
      isNull,
      reason: 'wait for settings',
    );
    expect(
      onboardingRedirect(OnboardingStage.welcome, Routes.home),
      Routes.welcome,
    );
    expect(
      onboardingRedirect(OnboardingStage.welcome, Routes.addTransaction),
      Routes.welcome,
    );
    expect(onboardingRedirect(OnboardingStage.welcome, Routes.welcome), isNull);
    expect(
      onboardingRedirect(OnboardingStage.setup, Routes.welcome),
      Routes.setup,
    );
    expect(
      onboardingRedirect(OnboardingStage.setup, Routes.home),
      Routes.setup,
    );
    expect(onboardingRedirect(OnboardingStage.setup, Routes.setup), isNull);
    expect(
      onboardingRedirect(OnboardingStage.done, Routes.welcome),
      Routes.home,
    );
    expect(onboardingRedirect(OnboardingStage.done, Routes.setup), Routes.home);
    expect(onboardingRedirect(OnboardingStage.done, Routes.reports), isNull);
  });

  /// The real router without the Google-fonts theme.
  Future<void> pumpApp(WidgetTester tester, {AuthService? auth}) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 3, 9)),
          if (auth != null) authServiceProvider.overrideWithValue(auth),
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

  Future<String?> kv(WidgetTester tester, String key) async =>
      await tester.runAsync<String?>(() => db.readKv(key));

  testWidgets(
    'first launch shows welcome; guest goes to setup and is remembered',
    (tester) async {
      await pumpApp(tester);
      expect(find.text('เงินของคุณ\nชัดเจนในทุกบาท'), findsOneWidget);

      await tester.tap(find.text('ใช้งานแบบไม่ล็อกอิน (เก็บข้อมูลในเครื่อง)'));
      await tester.pumpAndSettle();

      expect(find.text('ดำเนินการต่อด้วย Google'), findsNothing);
      expect(find.text('ข้ามไปก่อน'), findsOneWidget, reason: 'A3 setup');
      expect(await kv(tester, KvKeys.signInMode), 'guest');

      await unmount(tester);
    },
  );

  testWidgets('returning user skips welcome', (tester) async {
    await tester.runAsync(() async {
      await db.writeKv(KvKeys.signInMode, 'guest');
      await db.writeKv(KvKeys.setupDone, '1');
    });
    await pumpApp(tester);
    expect(find.text('ดำเนินการต่อด้วย Google'), findsNothing);
    expect(find.byKey(const Key('net')), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Google not configured explains and stays', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('ดำเนินการต่อด้วย Google'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ยังเข้าสู่ระบบไม่ได้'), findsOneWidget);
    expect(find.text('ดำเนินการต่อด้วย Google'), findsOneWidget);
    expect(await kv(tester, KvKeys.signInMode), isNull);
    await unmount(tester);
  });

  testWidgets('Google sign-in stores mode and name', (tester) async {
    await pumpApp(
      tester,
      auth: _FakeAuth(
        const AuthAccount(email: 'a@example.com', displayName: 'มานี'),
      ),
    );
    await tester.tap(find.text('ดำเนินการต่อด้วย Google'));
    await tester.pumpAndSettle();
    expect(
      find.text('ยินดีต้อนรับ, มานี'),
      findsOneWidget,
      reason: 'A3 prefilled',
    );
    expect(await kv(tester, KvKeys.signInMode), 'google');
    expect(await kv(tester, KvKeys.displayName), 'มานี');
    await unmount(tester);
  });

  testWidgets('Apple sign-in stores mode, name and email', (tester) async {
    await pumpApp(
      tester,
      auth: _FakeAuth(
        const AuthAccount(
          email: 'x@privaterelay.appleid.com',
          displayName: 'มานี',
        ),
      ),
    );
    await tester.tap(find.text('ดำเนินการต่อด้วย Apple'));
    await tester.pumpAndSettle();
    expect(find.text('ยินดีต้อนรับ, มานี'), findsOneWidget);
    expect(await kv(tester, KvKeys.signInMode), 'apple');
    expect(await kv(tester, KvKeys.email), 'x@privaterelay.appleid.com');
    await unmount(tester);
  });

  testWidgets('cancelled Google sign-in stays on welcome', (tester) async {
    await pumpApp(tester, auth: _FakeAuth(null));
    await tester.tap(find.text('ดำเนินการต่อด้วย Google'));
    await tester.pumpAndSettle();
    expect(find.text('ดำเนินการต่อด้วย Google'), findsOneWidget);
    expect(await kv(tester, KvKeys.signInMode), isNull);
    await unmount(tester);
  });
}
