import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/data/database.dart';
import 'package:gastos/data/repositories/category_repository.dart';
import 'package:gastos/data/repositories/transaction_repository.dart';

import 'category_repository_test.dart' show createTestDatabase;

void main() {
  late AppDatabase db;
  late CategoryRepository categories;
  late TransactionRepository transactions;

  setUp(() {
    db = createTestDatabase();
    categories = CategoryRepository(db);
    transactions = TransactionRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<Category> category(String name, TransactionType type) async {
    final list = await categories.getByType(type);
    return list.firstWhere((c) => c.name == name);
  }

  group('Totales del mes', () {
    test('separa ingresos y gastos y calcula el balance', () async {
      final comida = await category('Comida', TransactionType.expense);
      final mesada = await category('Mesada', TransactionType.income);

      await transactions.create(
        amountCents: 1000,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 5),
      );
      await transactions.create(
        amountCents: 2500,
        type: TransactionType.income,
        categoryId: mesada.id,
        date: DateTime(2026, 11, 7),
      );
      // Movimiento de otro mes: no debe contar.
      await transactions.create(
        amountCents: 9999,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 10, 31),
      );

      final totals = await transactions.getMonthTotals(DateTime(2026, 11));

      expect(totals.incomeCents, 2500);
      expect(totals.expenseCents, 1000);
      expect(totals.balanceCents, 1500);
    });

    test('un mes sin movimientos da totales en cero', () async {
      final totals = await transactions.getMonthTotals(DateTime(2026, 2));
      expect(totals.incomeCents, 0);
      expect(totals.expenseCents, 0);
      expect(totals.balanceCents, 0);
    });
  });

  group('Consulta de movimientos', () {
    late Category comida;
    late Category transporte;
    late Category mesada;

    setUp(() async {
      comida = await category('Comida', TransactionType.expense);
      transporte = await category('Transporte', TransactionType.expense);
      mesada = await category('Mesada', TransactionType.income);
    });

    test('ordena por fecha descendente', () async {
      await transactions.create(
        amountCents: 100,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 3),
      );
      await transactions.create(
        amountCents: 200,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 20),
      );
      await transactions.create(
        amountCents: 300,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 11),
      );

      final items = await transactions.watchMonth(DateTime(2026, 11)).first;

      expect(
        items.map((t) => t.amountCents).toList(),
        [200, 300, 100],
      );
    });

    test('filtra por tipo', () async {
      await transactions.create(
        amountCents: 100,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 3),
      );
      await transactions.create(
        amountCents: 200,
        type: TransactionType.income,
        categoryId: mesada.id,
        date: DateTime(2026, 11, 4),
      );

      final items = await transactions
          .watchMonth(
            DateTime(2026, 11),
            filter: const TransactionFilter(type: TransactionType.income),
          )
          .first;

      expect(items.length, 1);
      expect(items.single.type, TransactionType.income.value);
    });

    test('filtra por categoría', () async {
      await transactions.create(
        amountCents: 100,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 3),
      );
      await transactions.create(
        amountCents: 200,
        type: TransactionType.expense,
        categoryId: transporte.id,
        date: DateTime(2026, 11, 4),
      );

      final items = await transactions
          .watchMonth(
            DateTime(2026, 11),
            filter: TransactionFilter(categoryId: transporte.id),
          )
          .first;

      expect(items.length, 1);
      expect(items.single.categoryId, transporte.id);
    });

    test('busca en la nota sin distinguir mayúsculas', () async {
      await transactions.create(
        amountCents: 100,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 3),
        note: 'Compra en el supermercado',
      );
      await transactions.create(
        amountCents: 200,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 4),
        note: 'Farmacia',
      );

      final items = await transactions
          .watchMonth(
            DateTime(2026, 11),
            filter: const TransactionFilter(noteQuery: 'SUPERMERCADO'),
          )
          .first;

      expect(items.length, 1);
      expect(items.single.note, 'Compra en el supermercado');
    });

    test('los comodines de la búsqueda se escapan', () async {
      await transactions.create(
        amountCents: 100,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 3),
        note: '50% de descuento',
      );
      await transactions.create(
        amountCents: 200,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 4),
        note: 'Promoción',
      );

      final items = await transactions
          .watchMonth(
            DateTime(2026, 11),
            filter: const TransactionFilter(noteQuery: '%'),
          )
          .first;

      expect(items.length, 1);
      expect(items.single.note, '50% de descuento');
    });

    test('la nota se guarda nula si está vacía', () async {
      final id = await transactions.create(
        amountCents: 100,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 3),
        note: '   ',
      );

      final items = await transactions.watchMonth(DateTime(2026, 11)).first;
      expect(items.single.id, id);
      expect(items.single.note, isNull);
    });
  });

  group('Estadísticas', () {
    test('calcula el gasto por categoría del mes', () async {
      final comida = await category('Comida', TransactionType.expense);
      final transporte = await category('Transporte', TransactionType.expense);
      final mesada = await category('Mesada', TransactionType.income);

      await transactions.create(
        amountCents: 1000,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 3),
      );
      await transactions.create(
        amountCents: 500,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 4),
      );
      await transactions.create(
        amountCents: 700,
        type: TransactionType.expense,
        categoryId: transporte.id,
        date: DateTime(2026, 11, 5),
      );
      await transactions.create(
        amountCents: 9000,
        type: TransactionType.income,
        categoryId: mesada.id,
        date: DateTime(2026, 11, 6),
      );

      final spending = await transactions.getSpendingByCategory(
        DateTime(2026, 11),
      );

      expect(spending[comida.id], 1500);
      expect(spending[transporte.id], 700);
      expect(spending.containsKey(mesada.id), isFalse);
    });

    test('devuelve los últimos 6 meses con los meses vacíos en cero', () async {
      final comida = await category('Comida', TransactionType.expense);

      await transactions.create(
        amountCents: 999,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 10, 31),
      );
      await transactions.create(
        amountCents: 111,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 1),
      );

      final months = await transactions.getLastMonthsTotals(DateTime(2026, 11));

      expect(months.length, 6);
      expect(months.first.month, DateTime(2026, 6));
      expect(months.last.month, DateTime(2026, 11));
      expect(months[4].month, DateTime(2026, 10));
      expect(months[4].expenseCents, 999);
      expect(months[5].expenseCents, 111);
      expect(months[0].expenseCents, 0);
    });

    test('calcula el gasto acumulado de una categoría en el mes', () async {
      final comida = await category('Comida', TransactionType.expense);

      await transactions.create(
        amountCents: 1000,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 3),
      );
      await transactions.create(
        amountCents: 250,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 9),
      );

      expect(
        await transactions.getCategorySpending(comida.id, DateTime(2026, 11)),
        1250,
      );
    });
  });

  group('Alta, edición y borrado', () {
    test('rechaza montos no positivos', () async {
      final comida = await category('Comida', TransactionType.expense);

      expect(
        () => transactions.create(
          amountCents: 0,
          type: TransactionType.expense,
          categoryId: comida.id,
          date: DateTime(2026, 11, 3),
        ),
        throwsA(isA<InvalidAmountException>()),
      );
    });

    test('edita un movimiento existente', () async {
      final comida = await category('Comida', TransactionType.expense);
      final transporte = await category('Transporte', TransactionType.expense);

      final id = await transactions.create(
        amountCents: 1000,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 3),
        note: 'Almuerzo',
      );

      await transactions.update(
        id: id,
        amountCents: 1500,
        type: TransactionType.expense,
        categoryId: transporte.id,
        date: DateTime(2026, 11, 4),
        note: 'Taxi',
      );

      final items = await transactions.watchMonth(DateTime(2026, 11)).first;
      final item = items.single;

      expect(item.amountCents, 1500);
      expect(item.categoryId, transporte.id);
      expect(item.date, DateTime(2026, 11, 4));
      expect(item.note, 'Taxi');
    });

    test('elimina y luego restaura (deshacer)', () async {
      final comida = await category('Comida', TransactionType.expense);

      await transactions.create(
        amountCents: 1000,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 3),
        note: 'Almuerzo',
      );

      final items = await transactions.watchMonth(DateTime(2026, 11)).first;
      final item = items.single;

      await transactions.delete(item.id);
      expect(
        (await transactions.watchMonth(DateTime(2026, 11)).first).isEmpty,
        isTrue,
      );

      await transactions.restore(
        amountCents: item.amountCents,
        type: TransactionType.fromValue(item.type),
        categoryId: item.categoryId,
        date: item.date,
        note: item.note,
      );

      final restored = await transactions.watchMonth(DateTime(2026, 11)).first;
      expect(restored.length, 1);
      expect(restored.single.amountCents, 1000);
      expect(restored.single.note, 'Almuerzo');
    });
  });
}
