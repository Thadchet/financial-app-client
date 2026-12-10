import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:financial_wallet/app.dart';
import 'package:financial_wallet/core/clock.dart';
import 'package:financial_wallet/db/database.dart';
import 'package:financial_wallet/db/providers.dart';
import 'package:financial_wallet/ui/icons.dart';
import 'package:financial_wallet/ui/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance() + 0.05, b.computeLuminance() + 0.05);
  return x > y ? x / y : y / x;
}

void main() {
  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await initializeDateFormatting('th_TH');
  });
  tearDown(() => AppColors.current = AppPalette.light);

  test('dark palette text is readable', () {
    const p = AppPalette.dark;
    for (final bg in [p.bg, p.surface]) {
      for (final fg in [p.ink, p.muted, p.accent, p.expense, p.warnInk]) {
        expect(contrast(fg, bg), greaterThanOrEqualTo(4.5));
      }
    }
    expect(contrast(p.accent, p.accentSoft), greaterThanOrEqualTo(4.5));
    expect(contrast(p.expense, p.expenseSoft), greaterThanOrEqualTo(4.5));
    expect(contrast(p.warnInk, p.warnSoft), greaterThanOrEqualTo(4.5));
    expect(contrast(Colors.white, p.accentFill), greaterThanOrEqualTo(4.5));
  });

  test('user colors stay as picked in light and are lifted in dark', () {
    for (final c in categoryColorChoices) {
      expect(userColor(c), Color(c));
    }
    AppColors.current = AppPalette.dark;
    for (final c in [...categoryColorChoices, 0xFF000000]) {
      expect(
        contrast(userColor(c), AppColors.surface),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  test('reset keeps the theme choice', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.writeKv(KvKeys.themeMode, 'dark');
    await db.resetAll();
    expect(await db.readKv(KvKeys.themeMode), 'dark');
  });

  testWidgets('follows the phone until a theme is picked', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      await db.writeKv(KvKeys.signInMode, 'guest');
      await db.writeKv(KvKeys.setupDone, '1');
    });
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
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

    Color titleColor() =>
        tester.widget<Text>(find.text('บัญชีของฉัน')).style!.color!;
    Brightness theme() =>
        Theme.of(tester.element(find.text('บัญชีของฉัน'))).brightness;

    expect(titleColor(), AppPalette.light.ink);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(titleColor(), AppPalette.dark.ink);
    expect(theme(), Brightness.dark);

    await tester.tap(find.byKey(const Key('account-theme')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('theme-light')));
    await tester.pumpAndSettle();
    expect(await tester.runAsync(() => db.readKv(KvKeys.themeMode)), 'light');
    expect(titleColor(), AppPalette.light.ink);
    expect(theme(), Brightness.light);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
    await tester.runAsync(db.close);
  });
}
