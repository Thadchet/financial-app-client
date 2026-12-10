import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../db/database.dart';
import '../features/accounts/accounts_screen.dart';
import '../features/budgets/budget_detail_screen.dart';
import '../features/budgets/budgets_screen.dart';
import '../features/settings/devices_screen.dart';
import '../features/auth/onboarding.dart';
import '../features/auth/setup_screen.dart';
import '../features/auth/welcome_screen.dart';
import '../features/categories/categories_screen.dart';
import '../features/home/home_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/settings/more_screen.dart';
import '../features/transactions/add_transaction_screen.dart';
import '../features/transactions/transactions_screen.dart';
import 'app_shell.dart';

abstract final class Routes {
  static const welcome = '/welcome';
  static const setup = '/setup';
  static const home = '/';
  static const transactions = '/transactions';
  static const reports = '/reports';
  static const more = '/more';
  static const addTransaction = '/transaction/new';
  static String editTransaction(String id) => '/transaction/$id';
  static const categories = '/categories';
  static const accounts = '/accounts';
  static const devices = '/devices';
  static const budgets = '/budgets';
  static String budget(String id) => '/budget/$id';
  static String categoriesFor(EntryKind kind) =>
      '$categories?kind=${kind.name}';
}

/// Where a location should go during first launch, or null to stay.
/// Users are held on A1 until they pick guest/Google, then on A3 until setup
/// is finished or skipped; after that both screens are skipped.
String? onboardingRedirect(OnboardingStage? stage, String location) {
  final target = switch (stage) {
    null => null, // still loading
    OnboardingStage.welcome => Routes.welcome,
    OnboardingStage.setup => Routes.setup,
    OnboardingStage.done => null,
  };
  if (target != null) return location == target ? null : target;
  if (stage == OnboardingStage.done &&
      (location == Routes.welcome || location == Routes.setup)) {
    return Routes.home;
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run redirects when the mode changes without rebuilding the router
  // (which would reset navigation).
  final refresh = ValueNotifier(0);
  ref.listen(onboardingStageProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: Routes.home,
    refreshListenable: refresh,
    redirect: (_, state) => onboardingRedirect(
      ref.read(onboardingStageProvider),
      state.matchedLocation,
    ),
    routes: [
      GoRoute(path: Routes.welcome, builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: Routes.setup, builder: (_, _) => const SetupScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.transactions,
                builder: (_, _) => const TransactionsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.reports,
                builder: (_, _) => const ReportsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.more, builder: (_, _) => const MoreScreen()),
            ],
          ),
        ],
      ),
      GoRoute(
        path: Routes.addTransaction,
        pageBuilder: (_, _) => const MaterialPage(
          fullscreenDialog: true,
          child: AddTransactionScreen(),
        ),
      ),
      // Must stay after '/transaction/new' so "new" isn't taken as an id.
      GoRoute(
        path: '/transaction/:id',
        pageBuilder: (_, state) => MaterialPage(
          fullscreenDialog: true,
          child: AddTransactionScreen(editId: state.pathParameters['id']),
        ),
      ),
      GoRoute(path: Routes.budgets, builder: (_, _) => const BudgetsScreen()),
      GoRoute(
        path: '/budget/:id',
        builder: (_, state) =>
            BudgetDetailScreen(budgetId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.categories,
        builder: (_, state) => CategoriesScreen(
          initialKind:
              EntryKind.values.asNameMap()[state.uri.queryParameters['kind']] ??
              EntryKind.expense,
        ),
      ),
      GoRoute(path: Routes.accounts, builder: (_, _) => const AccountsScreen()),
      GoRoute(path: Routes.devices, builder: (_, _) => const DevicesScreen()),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
