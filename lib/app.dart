import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/auth/onboarding.dart';
import 'features/settings/settings_providers.dart';
import 'l10n/strings.dart';
import 'router/router.dart';
import 'sync/sync_controller.dart';
import 'ui/theme.dart';
import 'ui/tokens.dart';

class WalletApp extends ConsumerStatefulWidget {
  const WalletApp({super.key});

  @override
  ConsumerState<WalletApp> createState() => _WalletAppState();
}

class _WalletAppState extends ConsumerState<WalletApp> {
  (AppLanguage, Brightness)? _applied;

  @override
  Widget build(BuildContext context) {
    // Keeps background sync running for signed-in Google users.
    ref.listen(syncControllerProvider, (_, _) {});
    final onboarding = ref.watch(onboardingStageProvider);
    final language = ref.watch(languageProvider).value;
    final themeMode = ref.watch(themeModeProvider).value;
    final brightness = switch (themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system || null => MediaQuery.platformBrightnessOf(context),
    };
    AppColors.current = AppPalette.of(brightness);
    // Hold a plain background until we know whether this is a first launch,
    // so the home screen never flashes before the welcome screen.
    if (onboarding == null || language == null || themeMode == null) {
      return ColoredBox(color: AppColors.bg);
    }
    S.current = S.of(language);
    // Strings and colors are read from globals rather than inherited, so
    // rebuild every widget once either changes.
    final applied = (language, brightness);
    if (_applied != null && _applied != applied) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _rebuildAll());
    }
    _applied = applied;
    return MaterialApp.router(
      title: 'Money Crisis',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      // Our colors switch at once; don't let Material's fade behind them.
      themeAnimationDuration: Duration.zero,
      locale: language == AppLanguage.th
          ? const Locale('th', 'TH')
          : const Locale('en'),
      supportedLocales: const [Locale('th', 'TH'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
      builder: (_, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppColors.isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: child!,
      ),
    );
  }
}

void _rebuildAll() {
  void mark(Element e) {
    e.markNeedsBuild();
    e.visitChildren(mark);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(mark);
}
