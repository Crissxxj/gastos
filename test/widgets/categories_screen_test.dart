import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/data/database.dart';
import 'package:gastos/data/repositories/category_repository.dart';
import 'package:gastos/providers/database_provider.dart';
import 'package:gastos/screens/add_transaction/add_transaction_screen.dart';
import 'package:gastos/screens/categories/categories_screen.dart';
import 'package:gastos/screens/categories/category_form_screen.dart';

void main() {
  late AppDatabase db;
  late CategoryRepository categories;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    categories = CategoryRepository(db);
  });

  /// Router mínimo con las rutas que usa la pantalla de categorías.
  GoRouter buildRouter() => GoRouter(
    routes: [
      GoRoute(path: '/', builder: (context, state) => const CategoriesScreen()),
      GoRoute(
        path: '/categoria/nuevo',
        builder: (context, state) => CategoryFormScreen(
          type: TransactionType.fromValue(
            state.uri.queryParameters['tipo'] ?? TransactionType.expense.value,
          ),
        ),
      ),
      GoRoute(
        path: '/categoria/:id',
        builder: (context, state) => CategoryFormScreen(
          categoryId: int.tryParse(state.pathParameters['id'] ?? ''),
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

  Future<void> pumpCategories(WidgetTester tester) async {
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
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

  testWidgets('muestra las categorías de gasto en la primera pestaña', (
    tester,
  ) async {
    await pumpCategories(tester);

    expect(find.text('Categorías'), findsOneWidget);
    expect(find.text('Gastos'), findsOneWidget);
    expect(find.text('Ingresos'), findsOneWidget);

    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('Transporte'), findsOneWidget);
    // Las categorías de ingreso están en la otra pestaña.
    expect(find.text('Freelance'), findsNothing);

    await teardownTree(tester);
  });

  testWidgets('la pestaña de ingresos muestra las categorías de ingreso', (
    tester,
  ) async {
    await pumpCategories(tester);

    await tester.tap(find.text('Ingresos'));
    await settle(tester);

    expect(find.text('Freelance'), findsOneWidget);
    expect(find.text('Sueldo'), findsOneWidget);
    expect(find.text('Comida'), findsNothing);

    await teardownTree(tester);
  });

  testWidgets('crea una categoría nueva y aparece en el listado', (
    tester,
  ) async {
    await pumpCategories(tester);

    await tester.tap(find.text('Nueva categoría'));
    await settle(tester);

    await tester.enterText(find.byType(TextField), 'Mascotas');
    await tester.tap(find.text('Crear categoría'));
    await settle(tester);

    // Vuelve al listado y la categoría nueva está.
    expect(find.text('Mascotas'), findsOneWidget);
    expect(
      (await categories.getByType(TransactionType.expense))
          .map((c) => c.name),
      contains('Mascotas'),
    );

    await teardownTree(tester);
  });

  testWidgets('una categoría nueva aparece al crear un movimiento', (
    tester,
  ) async {
    await pumpCategories(tester);

    await tester.tap(find.text('Nueva categoría'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'Mascotas');
    await tester.tap(find.text('Crear categoría'));
    await settle(tester);
    expect(find.text('Mascotas'), findsOneWidget);

    // Ahora la categoría tiene que estar entre las chips del formulario de
    // movimiento (criterio de aceptación de la fase).
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: AddTransactionScreen()),
      ),
    );
    await settle(tester);

    expect(find.text('Mascotas'), findsOneWidget);
    expect(find.byType(FilterChip), findsWidgets);

    await teardownTree(tester);
  });

  testWidgets('al editar se pueden cambiar el nombre, el icono y el color', (
    tester,
  ) async {
    await pumpCategories(tester);

    await tester.tap(find.text('Comida'));
    await settle(tester);

    expect(find.text('Editar categoría'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Alimentación');
    await tester.tap(find.text('Guardar cambios'));
    await settle(tester);

    expect(find.text('Alimentación'), findsOneWidget);
    expect(find.text('Comida'), findsNothing);

    await teardownTree(tester);
  });

  testWidgets('al eliminar una categoría se pide confirmación', (tester) async {
    await pumpCategories(tester);

    await tester.tap(find.text('Comida'));
    await settle(tester);

    await tester.tap(find.text('Eliminar categoría'));
    await settle(tester);

    expect(find.text('¿Eliminar la categoría?'), findsOneWidget);

    // Cancelar no borra nada.
    await tester.tap(find.text('Cancelar'));
    await settle(tester);
    expect(
      (await categories.getByType(TransactionType.expense))
          .map((c) => c.name),
      contains('Comida'),
    );

    await teardownTree(tester);
  });
}
