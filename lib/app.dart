import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/auth/onboarding.dart';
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
    // Hold a plain background until we know whether this is a first launch,
    // so the home screen never flashes before the welcome screen.
    if (ref.watch(onboardingStageProvider) == null) {
      return const ColoredBox(color: AppColors.bg);
    }
    return MaterialApp.router(
      title: 'Money Crisis',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      locale: const Locale('th', 'TH'),
      supportedLocales: const [Locale('th', 'TH'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
