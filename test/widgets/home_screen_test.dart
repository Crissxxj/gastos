import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/providers/transaction_providers.dart';
import 'package:gastos/screens/home/home_screen.dart';
import 'package:gastos/widgets/transaction_tile.dart';

import '../support/fakes.dart';

void main() {
  late TestHarness harness;
  late ProviderContainer container;

  setUp(() async {
    harness = TestHarness();
    await harness.seedCategories();
    container = harness.container();
  });

  /// Avanza el reloj unas cuantas veces para que los streams entreguen los
  /// datos y el árbol se repinte.
  ///
  /// No se usa `pumpAndSettle` porque el indicador de progreso anima de forma
  /// indefinida.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Monta la pantalla de Inicio con el contenedor de providers.
  Future<void> pumpHome(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await settle(tester);
  }

  /// Desmonta el árbol y cancela los streams.
  Future<void> teardownHome(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
    await tester.pump(const Duration(milliseconds: 1));
  }

  /// Id de la categoría de gasto "Comida".
  Future<String> comidaId() => harness.categoryId('Comida');

  /// Texto que está dentro de la tarjeta de resumen.
  ///
  /// Acota la búsqueda porque los importes también aparecen en las fichas de
  /// los movimientos.
  Finder summaryText(String text) => find.descendant(
    of: find.byKey(const Key('summary-card')),
    matching: find.text(text),
  );

  /// Texto que está dentro de la ficha de un movimiento.
  Finder tileText(String text) => find.descendant(
    of: find.byType(TransactionTile),
    matching: find.text(text),
  );

  testWidgets('muestra el resumen en cero y un estado vacío', (tester) async {
    await pumpHome(tester);

    expect(find.byKey(const Key('summary-card')), findsOneWidget);
    expect(find.text('Ingresos'), findsOneWidget);
    expect(find.text('Gastos'), findsOneWidget);
    expect(find.text('Balance'), findsOneWidget);
    // Ingresos, gastos y balance, todos a cero.
    expect(summaryText(r'$0,00'), findsNWidgets(3));

    expect(find.text('Todavía no hay movimientos'), findsOneWidget);
    expect(find.byType(TransactionTile), findsNothing);

    await teardownHome(tester);
  });

  testWidgets('los totales cambian al agregar un movimiento', (tester) async {
    await pumpHome(tester);

    await harness.transactions.create(
      amountCents: 1234,
      type: TransactionType.expense,
      categoryId: await comidaId(),
      date: DateTime.now(),
    );
    await settle(tester);

    // El gasto aparece en la tarjeta y el balance queda en negativo.
    expect(summaryText(r'$12,34'), findsOneWidget);
    expect(summaryText(r'-$12,34'), findsOneWidget);
    expect(find.byType(TransactionTile), findsOneWidget);
    expect(tileText(r'-$12,34'), findsOneWidget);
    expect(find.text('Todavía no hay movimientos'), findsNothing);

    await teardownHome(tester);
  });

  testWidgets('los totales vuelven a cero al borrar el movimiento', (
    tester,
  ) async {
    await pumpHome(tester);

    final id = await harness.transactions.create(
      amountCents: 1234,
      type: TransactionType.expense,
      categoryId: await comidaId(),
      date: DateTime.now(),
    );
    await settle(tester);
    expect(summaryText(r'$12,34'), findsOneWidget);

    await harness.transactions.delete(id);
    await settle(tester);

    expect(summaryText(r'$0,00'), findsNWidgets(3));
    expect(find.byType(TransactionTile), findsNothing);

    await teardownHome(tester);
  });

  testWidgets('al cambiar de mes se ven los totales de ese mes', (
    tester,
  ) async {
    await pumpHome(tester);

    await harness.transactions.create(
      amountCents: 5000,
      type: TransactionType.income,
      categoryId: await comidaId(),
      date: DateTime.now(),
    );
    await settle(tester);
    // Sin gastos, el ingreso y el balance son el mismo importe.
    expect(summaryText(r'$50,00'), findsNWidgets(2));

    // Mes siguiente: sin movimientos.
    container.read(selectedMonthProvider.notifier).next();
    await settle(tester);

    expect(summaryText(r'$0,00'), findsNWidgets(3));
    expect(find.byType(TransactionTile), findsNothing);

    // Y al volver al mes original, los totales reaparecen.
    container.read(selectedMonthProvider.notifier).previous();
    await settle(tester);

    expect(summaryText(r'$50,00'), findsNWidgets(2));
    expect(find.byType(TransactionTile), findsOneWidget);

    await teardownHome(tester);
  });

  testWidgets('lista como máximo los últimos 5 movimientos', (tester) async {
    await pumpHome(tester);

    final categoryId = await comidaId();
    for (var i = 1; i <= 6; i++) {
      await harness.transactions.create(
        amountCents: 100 * i,
        type: TransactionType.expense,
        categoryId: categoryId,
        date: DateTime.now(),
      );
    }
    await settle(tester);

    expect(find.byType(TransactionTile), findsNWidgets(5));

    await teardownHome(tester);
  });
}
