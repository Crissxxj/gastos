import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/screens/budgets/budget_form_screen.dart';
import 'package:gastos/screens/budgets/budgets_screen.dart';

import '../support/fakes.dart';

void main() {
  late TestHarness harness;
  late ProviderContainer container;

  setUp(() async {
    harness = TestHarness();
    await harness.seedCategories();
    container = harness.container();
  });

  /// Router mínimo con las rutas que usa la pantalla de presupuestos.
  GoRouter buildRouter() => GoRouter(
    routes: [
      GoRoute(path: '/', builder: (context, state) => const BudgetsScreen()),
      GoRoute(
        path: '/presupuesto/:id',
        builder: (context, state) =>
            BudgetFormScreen(categoryId: state.pathParameters['id'] ?? ''),
      ),
    ],
  );

  /// Avanza el reloj para que los streams entreguen los datos.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pumpBudgets(WidgetTester tester) async {
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: buildRouter()),
      ),
    );
    await settle(tester);
  }

  /// Cierra el foco y desmonta el árbol.
  Future<void> teardownTree(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    container.dispose();
  }

  testWidgets('lista las categorías de gasto', (tester) async {
    await pumpBudgets(tester);

    expect(find.text('Presupuestos'), findsOneWidget);
    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('Transporte'), findsOneWidget);
    // Las categorías de ingreso no tienen presupuesto.
    expect(find.text('Freelance'), findsNothing);

    await teardownTree(tester);
  });

  testWidgets('una categoría sin límite lo indica', (tester) async {
    await pumpBudgets(tester);

    expect(find.text('Sin límite'), findsNWidgets(8));

    await teardownTree(tester);
  });

  testWidgets('una categoría con límite muestra el gasto y el progreso', (
    tester,
  ) async {
    final comida = await harness.categoryId('Comida');
    await harness.budgets.upsert(
      categoryId: comida,
      month: DateTime.now(),
      limitCents: 10000,
    );
    await harness.transactions.create(
      amountCents: 4000,
      type: TransactionType.expense,
      categoryId: comida,
      date: DateTime.now(),
    );

    await pumpBudgets(tester);

    expect(find.text(r'$40,00 de $100,00 (40 %)'), findsOneWidget);
    expect(find.text('Sin límite'), findsNWidgets(7));

    await teardownTree(tester);
  });

  testWidgets('se puede crear un límite desde el formulario', (tester) async {
    await pumpBudgets(tester);

    await tester.tap(find.text('Comida'));
    await settle(tester);

    expect(find.text('Presupuesto'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '100');
    await tester.tap(find.text('Guardar'));
    await settle(tester);

    // Vuelve al listado con el límite puesto.
    expect(find.text(r'$0,00 de $100,00 (0 %)'), findsOneWidget);

    // Y se pidió el permiso de notificaciones (primera vez).
    expect(harness.notifications.permissionRequests, 1);

    await teardownTree(tester);
  });

  testWidgets('se puede quitar el límite con confirmación', (tester) async {
    final comida = await harness.categoryId('Comida');
    await harness.budgets.upsert(
      categoryId: comida,
      month: DateTime.now(),
      limitCents: 10000,
    );

    await pumpBudgets(tester);

    await tester.tap(find.text('Comida'));
    await settle(tester);

    await tester.tap(find.text('Quitar límite'));
    await settle(tester);

    expect(find.text('¿Quitar el límite?'), findsOneWidget);

    await tester.tap(find.text('Quitar'));
    await settle(tester);

    final budget = await harness.budgets.getForCategory(comida, DateTime.now());
    expect(budget, isNull);
    expect(find.text('Sin límite'), findsNWidgets(8));

    await teardownTree(tester);
  });

  testWidgets('el formulario avisa si el límite no es válido', (tester) async {
    await pumpBudgets(tester);

    await tester.tap(find.text('Comida'));
    await settle(tester);

    await tester.tap(find.text('Guardar'));
    await tester.pump();

    expect(find.text('Escribe un límite mayor que 0'), findsOneWidget);

    await teardownTree(tester);
  });
}
