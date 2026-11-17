import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants.dart';
import '../screens/add_transaction/add_transaction_screen.dart';
import '../screens/budgets/budget_form_screen.dart';
import '../screens/budgets/budgets_screen.dart';
import '../screens/categories/categories_screen.dart';
import '../screens/categories/category_form_screen.dart';
import '../screens/history/history_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/stats/stats_screen.dart';

/// Router principal: 4 pestañas preservando el estado de cada una.
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                name: 'inicio',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/historial',
                name: 'historial',
                builder: (context, state) => const HistoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/estadisticas',
                name: 'estadisticas',
                builder: (context, state) => const StatsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/presupuestos',
                name: 'presupuestos',
                builder: (context, state) => const BudgetsScreen(),
              ),
            ],
          ),
        ],
      ),
      // Alta y edición: van por encima de las pestañas, sin barra inferior.
      GoRoute(
        path: '/movimiento/nuevo',
        name: 'movimiento-nuevo',
        builder: (context, state) => const AddTransactionScreen(),
      ),
      GoRoute(
        path: '/movimiento/:id',
        name: 'movimiento-editar',
        builder: (context, state) => AddTransactionScreen(
          transactionId: int.tryParse(state.pathParameters['id'] ?? ''),
        ),
      ),
      // Categorías: también fuera del shell, sin barra inferior.
      GoRoute(
        path: '/categorias',
        name: 'categorias',
        builder: (context, state) => const CategoriesScreen(),
      ),      GoRoute(
        path: '/categoria/nuevo',
        name: 'categoria-nueva',
        builder: (context, state) => CategoryFormScreen(
          type: TransactionType.fromValue(
            state.uri.queryParameters['tipo'] ?? TransactionType.expense.value,
          ),
        ),
      ),
      GoRoute(
        path: '/categoria/:id',
        name: 'categoria-editar',
        builder: (context, state) => CategoryFormScreen(
          categoryId: int.tryParse(state.pathParameters['id'] ?? ''),
        ),
      ),
      // Presupuesto de una categoría: fuera del shell, sin barra inferior.
      GoRoute(
        path: '/presupuesto/:id',
        name: 'presupuesto',
        builder: (context, state) => BudgetFormScreen(
          categoryId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
        ),
      ),
      // Ajustes: fuera del shell, sin barra inferior.
      GoRoute(
        path: '/ajustes',
        name: 'ajustes',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
});

/// Contenedor de las 4 pestañas con la barra inferior.
class AppShell extends StatelessWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Historial',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline),
            selectedIcon: Icon(Icons.pie_chart),
            label: 'Estadísticas',
          ),
          NavigationDestination(
            icon: Icon(Icons.savings_outlined),
            selectedIcon: Icon(Icons.savings),
            label: 'Presupuestos',
          ),
        ],
      ),
    );
  }
}
