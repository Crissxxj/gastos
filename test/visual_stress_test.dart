import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/core/theme.dart';
import 'package:gastos/data/models.dart';
import 'package:gastos/screens/add_transaction/add_transaction_screen.dart';
import 'package:gastos/screens/budgets/budgets_screen.dart';
import 'package:gastos/screens/categories/categories_screen.dart';
import 'package:gastos/screens/debts/debt_form_screen.dart';
import 'package:gastos/screens/debts/debts_screen.dart';
import 'package:gastos/screens/history/history_screen.dart';
import 'package:gastos/screens/home/home_screen.dart';
import 'package:gastos/screens/login/login_screen.dart';
import 'package:gastos/screens/settings/settings_screen.dart';
import 'package:gastos/screens/stats/stats_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// Revisión de diseño en el peor caso: pantalla angosta (320 dp) y texto
/// grande del sistema (130 %). Si algo se desborda, el test falla.
void main() {
  testWidgets('ninguna pantalla se desborda con texto grande', (tester) async {
    SharedPreferences.setMockInitialValues({});

    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final harness = TestHarness();
    await harness.seedCategories();
    final container = harness.container();

    final comida = await harness.categoryId('Comida');
    await harness.transactions.create(
      amountCents: 1250,
      type: TransactionType.expense,
      categoryId: comida,
      date: DateTime.now(),
      note: 'Almuerzo con amigos del trabajo',
    );
    await harness.budgets.upsert(
      categoryId: comida,
      month: DateTime.now(),
      limitCents: 50000,
    );
    await harness.debts.create(
      name: 'María (hermana)',
      totalCents: 45000,
      dueDate: DateTime.now().add(const Duration(days: 3)),
      priority: DebtPriority.high,
      note: 'Me debe de la compra del mes',
    );

    final screens = <String, Widget>{
      'login': const LoginScreen(),
      'inicio': const HomeScreen(),
      'historial': const HistoryScreen(),
      'estadisticas': const StatsScreen(),
      'presupuestos': const BudgetsScreen(),
      'categorias': const CategoriesScreen(),
      'deudas': const DebtsScreen(),
      'form_deuda': const DebtFormScreen(),
      'ajustes': const SettingsScreen(),
      'form_movimiento': const AddTransactionScreen(),
    };

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      for (final entry in screens.entries) {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: entry.value,
            ),
          ),
        );
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
        expect(
          tester.takeException(),
          isNull,
          reason:
              'La pantalla "${entry.key}" se desborda con texto grande '
              '(${theme.brightness.name})',
        );
      }
    }

    container.dispose();
  });
}
