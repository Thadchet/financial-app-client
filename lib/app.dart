import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/auth/onboarding.dart';
import 'features/settings/settings_providers.dart';
import 'l10n/strings.dart';
import 'router/router.dart';
import 'sync/sync_controller.dart';
import 'ui/theme.dart';
import 'ui/tokens.dart';

class WalletApp extends ConsumerWidget {
  const WalletApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keeps background sync running for signed-in Google users.
    ref.listen(syncControllerProvider, (_, _) {});
    // Strings are read from S.current rather than inherited, so rebuild
    // every widget once the language changes.
    ref.listen(languageProvider, (prev, next) {
      final was = prev?.value;
      if (was == null || next.value == null || was == next.value) return;
      WidgetsBinding.instance.addPostFrameCallback((_) => _rebuildAll());
    });
    // Hold a plain background until we know whether this is a first launch,
    // so the home screen never flashes before the welcome screen.
    final language = ref.watch(languageProvider).value;
    if (ref.watch(onboardingStageProvider) == null || language == null) {
      return const ColoredBox(color: AppColors.bg);
    }
    S.current = S.of(language);
    return MaterialApp.router(
      title: 'Money Crisis',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      locale: language == AppLanguage.th
          ? const Locale('th', 'TH')
          : const Locale('en'),
      supportedLocales: const [Locale('th', 'TH'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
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
