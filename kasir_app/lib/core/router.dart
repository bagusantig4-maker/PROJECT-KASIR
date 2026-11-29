import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/backup/backup_screen.dart';
import '../features/customers/customers_screen.dart';
import '../features/expenses/expenses_screen.dart';
import '../features/more/more_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/pos/pos_screen.dart';
import '../features/printing/printer_settings_screen.dart';
import '../features/products/category_management_screen.dart';
import '../features/products/products_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/settings/discount_management_screen.dart';
import '../features/settings/store_settings_screen.dart';
import '../features/transactions/transactions_screen.dart';
import '../l10n/app_localizations.dart';
import 'motion/motion_tokens.dart';
import 'motion/page_transitions.dart';

final appRouter = GoRouter(
  initialLocation: '/pos',
  routes: [
    GoRoute(
      path: '/onboarding',
      pageBuilder: (context, state) => buildPremiumPageTransition(
        key: state.pageKey,
        child: const OnboardingScreen(),
        isModal: true,
      ),
    ),
    GoRoute(
      path: '/',
      redirect: (_, __) => '/pos',
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return ScaffoldWithNavBar(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/pos',
              builder: (context, state) => const PosScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/products',
              builder: (context, state) => const ProductsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/transactions',
              builder: (context, state) => const TransactionsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/reports',
              builder: (context, state) => const ReportsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/more',
              builder: (context, state) => const MoreScreen(),
              routes: [
                GoRoute(
                  path: 'customers',
                  pageBuilder: (context, state) => buildPremiumPageTransition(
                    key: state.pageKey,
                    child: const CustomersScreen(),
                  ),
                ),
                GoRoute(
                  path: 'expenses',
                  pageBuilder: (context, state) => buildPremiumPageTransition(
                    key: state.pageKey,
                    child: const ExpensesScreen(),
                  ),
                ),
                GoRoute(
                  path: 'settings',
                  pageBuilder: (context, state) => buildPremiumPageTransition(
                    key: state.pageKey,
                    child: const StoreSettingsScreen(),
                  ),
                ),
                GoRoute(
                  path: 'printer',
                  pageBuilder: (context, state) => buildPremiumPageTransition(
                    key: state.pageKey,
                    child: const PrinterSettingsScreen(),
                  ),
                ),
                GoRoute(
                  path: 'discounts',
                  pageBuilder: (context, state) => buildPremiumPageTransition(
                    key: state.pageKey,
                    child: const DiscountManagementScreen(),
                  ),
                ),
                GoRoute(
                  path: 'categories',
                  pageBuilder: (context, state) => buildPremiumPageTransition(
                    key: state.pageKey,
                    child: const CategoryManagementScreen(),
                  ),
                ),
                GoRoute(
                  path: 'backup',
                  pageBuilder: (context, state) => buildPremiumPageTransition(
                    key: state.pageKey,
                    child: const BackupScreen(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);

class ScaffoldWithNavBar extends StatelessWidget {
  const ScaffoldWithNavBar({
    required this.navigationShell,
    super.key,
  });

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    if (index != navigationShell.currentIndex) {
      MotionTokens.selectionClick();
    }
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: isDark
                  ? const Color(0xFF2A2E35)
                  : const Color(0xFFE5E8EC),
              width: 0.8,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _onDestinationSelected,
          height: 64,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.point_of_sale_outlined),
              selectedIcon: const Icon(Icons.point_of_sale),
              label: l10n?.navPos ?? 'Kasir',
            ),
            NavigationDestination(
              icon: const Icon(Icons.inventory_2_outlined),
              selectedIcon: const Icon(Icons.inventory_2),
              label: l10n?.navProducts ?? 'Produk',
            ),
            NavigationDestination(
              icon: const Icon(Icons.receipt_long_outlined),
              selectedIcon: const Icon(Icons.receipt_long),
              label: l10n?.navTransactions ?? 'Transaksi',
            ),
            NavigationDestination(
              icon: const Icon(Icons.bar_chart_outlined),
              selectedIcon: const Icon(Icons.bar_chart),
              label: l10n?.navReports ?? 'Laporan',
            ),
            NavigationDestination(
              icon: const Icon(Icons.more_horiz_outlined),
              selectedIcon: const Icon(Icons.more_horiz),
              label: l10n?.navMore ?? 'Lainnya',
            ),
          ],
        ),
      ),
    );
  }
}
