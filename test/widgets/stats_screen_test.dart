import 'package:drift/native.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/data/database.dart';
import 'package:gastos/data/repositories/category_repository.dart';
import 'package:gastos/data/repositories/transaction_repository.dart';
import 'package:gastos/providers/database_provider.dart';
import 'package:gastos/screens/stats/stats_screen.dart';

void main() {
  late AppDatabase db;
  late TransactionRepository transactions;
  late CategoryRepository categories;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    transactions = TransactionRepository(db);
    categories = CategoryRepository(db);
  });

  /// Avanza el reloj fake para que los streams entreguen los datos.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pumpStats(WidgetTester tester) async {
    tester.view.physicalSize = const Size(500, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: StatsScreen()),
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

  testWidgets('el gráfico circular cuadra con los movimientos del mes', (
    tester,
  ) async {
    await pumpStats(tester);

    await transactions.create(
      amountCents: 1000,
      type: TransactionType.expense,
      categoryId: await categoryId('Comida'),
      date: DateTime.now(),
    );
    await transactions.create(
      amountCents: 3000,
      type: TransactionType.expense,
      categoryId: await categoryId('Transporte'),
      date: DateTime.now(),
    );
    await settle(tester);

    // Leyenda con el nombre, el importe y el porcentaje de cada categoría.
    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('Transporte'), findsOneWidget);
    expect(find.text(r'$10,00'), findsOneWidget);
    expect(find.text(r'$30,00'), findsOneWidget);
    expect(find.text('25%'), findsWidgets);
    expect(find.text('75%'), findsWidgets);

    // El total del mes.
    expect(find.text(r'Total: $40,00'), findsOneWidget);

    await teardownTree(tester);
  });

  testWidgets('avisa de la categoría en la que más se gastó', (tester) async {
    await pumpStats(tester);

    await transactions.create(
      amountCents: 1000,
      type: TransactionType.expense,
      categoryId: await categoryId('Comida'),
      date: DateTime.now(),
    );
    await transactions.create(
      amountCents: 3000,
      type: TransactionType.expense,
      categoryId: await categoryId('Transporte'),
      date: DateTime.now(),
    );
    await settle(tester);

    expect(find.textContaining('gastaste más en Transporte'), findsOneWidget);
    expect(find.textContaining(r'$30,00'), findsWidgets);
    expect(find.textContaining('75 % del total'), findsOneWidget);

    await teardownTree(tester);
  });

  testWidgets('los ingresos no cuentan como gasto por categoría', (
    tester,
  ) async {
    await pumpStats(tester);

    await transactions.create(
      amountCents: 50000,
      type: TransactionType.income,
      categoryId: await categoryId('Comida'),
      date: DateTime.now(),
    );
    await settle(tester);

    // Sin gastos no hay gráfico circular.
    expect(find.byType(PieChart), findsNothing);
    expect(find.text('No hay gastos registrados en este mes.'), findsOneWidget);

    await teardownTree(tester);
  });

  testWidgets('se dibujan el gráfico circular y el de barras', (tester) async {
    await pumpStats(tester);

    await transactions.create(
      amountCents: 1000,
      type: TransactionType.expense,
      categoryId: await categoryId('Comida'),
      date: DateTime.now(),
    );
    await settle(tester);

    expect(find.byType(PieChart), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
    expect(find.text('Ingresos vs gastos'), findsOneWidget);
    expect(find.text('Ingresos'), findsOneWidget);
    expect(find.text('Gastos'), findsWidgets);

    await teardownTree(tester);
  });

  testWidgets('los totales por mes coinciden con el historial', (tester) async {
    await pumpStats(tester);

    final month = DateTime.now();
    await transactions.create(
      amountCents: 1000,
      type: TransactionType.expense,
      categoryId: await categoryId('Comida'),
      date: month,
    );
    await transactions.create(
      amountCents: 2000,
      type: TransactionType.income,
      categoryId: await categoryId('Comida'),
      date: month,
    );
    await settle(tester);

    final totals = await transactions.getLastMonthsTotals(month);
    final current = totals.last;

    expect(current.month.year, month.year);
    expect(current.month.month, month.month);
    expect(current.incomeCents, 2000);
    expect(current.expenseCents, 1000);

    await teardownTree(tester);
  });
}
