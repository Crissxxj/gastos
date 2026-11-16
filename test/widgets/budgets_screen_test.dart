import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/data/database.dart';
import 'package:gastos/data/repositories/budget_repository.dart';
import 'package:gastos/data/repositories/category_repository.dart';
import 'package:gastos/data/repositories/transaction_repository.dart';
import 'package:gastos/providers/budget_providers.dart';
import 'package:gastos/providers/database_provider.dart';
import 'package:gastos/screens/budgets/budget_form_screen.dart';
import 'package:gastos/screens/budgets/budgets_screen.dart';
import 'package:gastos/services/notification_service.dart';

/// Servicio de notificaciones falso: anota si se pidió el permiso.
class FakeNotificationService extends NotificationService {
  int permissionRequests = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> areEnabled() async => true;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return true;
  }

  @override
  Future<void> showBudgetAlert({
    required int id,
    required String title,
    required String body,
  }) async {}
}

void main() {
  late AppDatabase db;
  late CategoryRepository categories;
  late TransactionRepository transactions;
  late BudgetRepository budgets;
  late FakeNotificationService notifications;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    categories = CategoryRepository(db);
    transactions = TransactionRepository(db);
    budgets = BudgetRepository(db);
    notifications = FakeNotificationService();
  });

  /// Router mínimo con las rutas que usa la pantalla de presupuestos.
  GoRouter buildRouter() => GoRouter(
    routes: [
      GoRoute(path: '/', builder: (context, state) => const BudgetsScreen()),
      GoRoute(
        path: '/presupuesto/:id',
        builder: (context, state) => BudgetFormScreen(
          categoryId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
        ),
      ),
    ],
  );

  /// Avanza el reloj fake para que los streams entreguen los datos.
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
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(notifications),
        ],
        child: MaterialApp.router(routerConfig: buildRouter()),
      ),
    );
    await settle(tester);
  }

  /// Cierra el foco, desmonta el árbol y cierra la base de datos.
  Future<void> teardownTree(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  }

  /// Id de una categoría por su nombre.
  Future<int> categoryId(String name) async {
    final list = await categories.getByType(TransactionType.expense);
    return list.firstWhere((c) => c.name == name).id;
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
    final comida = await categoryId('Comida');
    await budgets.upsert(categoryId: comida, month: DateTime.now(), limitCents: 10000);
    await transactions.create(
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
    expect(notifications.permissionRequests, 1);

    await teardownTree(tester);
  });

  testWidgets('se puede quitar el límite con confirmación', (tester) async {
    final comida = await categoryId('Comida');
    await budgets.upsert(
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

    final budget = await budgets.getForCategory(comida, DateTime.now());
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
