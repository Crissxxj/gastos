import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants.dart';
import '../screens/add_transaction/add_transaction_screen.dart';
import '../screens/budgets/budget_form_screen.dart';
import '../screens/budgets/budgets_screen.dart';
import '../screens/categories/categories_screen.dart';
import '../screens/categories/category_form_screen.dart';
import '../screens/debts/debt_form_screen.dart';
import '../screens/debts/debts_screen.dart';
import '../screens/history/history_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/login/login_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/stats/stats_screen.dart';
import '../providers/auth_providers.dart';

/// Reemite un `notifyListeners` por cada emisión del stream de sesión: así el
/// router reevalúa el `redirect` al entrar o salir (Fase 9).
class _AuthRefreshListenable extends ChangeNotifier {
  _AuthRefreshListenable(Stream<Object?> stream) {
    stream.listen((_) => notifyListeners());
  }
}

/// Router principal: 4 pestañas preservando el estado de cada una.
///
/// Con sesión cerrada solo se puede navegar a `/login` (Fase 9).
final appRouterProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authServiceProvider);

  final listenable = _AuthRefreshListenable(auth.authStateChanges);
  ref.onDispose(listenable.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: listenable,
    redirect: (context, state) {
      // El stream puede tardar una emisión: el `currentUser` del SDK es el
      // mismo valor y responde de inmediato.
      final user = ref.read(authStateProvider).value ?? auth.currentUser;
      final atLogin = state.matchedLocation == '/login';

      if (user == null) return atLogin ? null : '/login';
      return atLogin ? '/' : null;
    },
    routes: [
      // Inicio de sesión (Fase 9): la única pantalla sin sesión.
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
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
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/deudas',
                name: 'deudas',
                builder: (context, state) => const DebtsScreen(),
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
          transactionId: state.pathParameters['id'],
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
          categoryId: state.pathParameters['id'],
        ),
      ),
      // Presupuesto de una categoría: fuera del shell, sin barra inferior.
      GoRoute(
        path: '/presupuesto/:id',
        name: 'presupuesto',
        builder: (context, state) => BudgetFormScreen(
          categoryId: state.pathParameters['id'] ?? '',
        ),
      ),
      // Deudas: alta y edición, fuera del shell (Fase 10).
      GoRoute(
        path: '/deuda/nueva',
        name: 'deuda-nueva',
        builder: (context, state) => const DebtFormScreen(),
      ),
      GoRoute(
        path: '/deuda/:id',
        name: 'deuda-editar',
        builder: (context, state) => DebtFormScreen(
          debtId: state.pathParameters['id'],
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
          NavigationDestination(
            icon: Icon(Icons.credit_card_off_outlined),
            selectedIcon: Icon(Icons.credit_card_off),
            label: 'Deudas',
          ),
        ],
      ),
    );
  }
}
