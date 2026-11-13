import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/data/database.dart';
import 'package:gastos/data/repositories/budget_repository.dart';
import 'package:gastos/data/repositories/category_repository.dart';

import 'category_repository_test.dart' show createTestDatabase;

void main() {
  late AppDatabase db;
  late CategoryRepository categories;
  late BudgetRepository budgets;

  setUp(() {
    db = createTestDatabase();
    categories = CategoryRepository(db);
    budgets = BudgetRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<Category> comidaCategory() async {
    final list = await categories.getByType(TransactionType.expense);
    return list.firstWhere((c) => c.name == 'Comida');
  }

  group('Presupuestos', () {
    test('crea un límite para el mes indicado', () async {
      final comida = await comidaCategory();
      final month = DateTime(2026, 11);

      await budgets.upsert(
        categoryId: comida.id,
        month: month,
        limitCents: 20000,
      );

      final budget = await budgets.getForCategory(comida.id, month);
      expect(budget?.limitCents, 20000);
      expect(budget?.year, 2026);
      expect(budget?.month, 11);
    });

    test('actualiza el límite si ya existe para el mismo mes', () async {
      final comida = await comidaCategory();
      final month = DateTime(2026, 11);

      await budgets.upsert(
        categoryId: comida.id,
        month: month,
        limitCents: 20000,
      );
      await budgets.upsert(
        categoryId: comida.id,
        month: month,
        limitCents: 35000,
      );

      final all = await budgets.watchMonth(month).first;
      expect(all.length, 1);
      expect(all.single.limitCents, 35000);
    });

    test('cada mes tiene su propio límite', () async {
      final comida = await comidaCategory();

      await budgets.upsert(
        categoryId: comida.id,
        month: DateTime(2026, 11),
        limitCents: 20000,
      );
      await budgets.upsert(
        categoryId: comida.id,
        month: DateTime(2026, 12),
        limitCents: 30000,
      );

      expect((await budgets.watchMonth(DateTime(2026, 11)).first).single.limitCents, 20000);
      expect((await budgets.watchMonth(DateTime(2026, 12)).first).single.limitCents, 30000);
    });

    test('rechaza límites no positivos', () async {
      final comida = await comidaCategory();

      expect(
        () => budgets.upsert(
          categoryId: comida.id,
          month: DateTime(2026, 11),
          limitCents: 0,
        ),
        throwsA(isA<InvalidBudgetLimitException>()),
      );
    });

    test('elimina el límite de una categoría', () async {
      final comida = await comidaCategory();
      final month = DateTime(2026, 11);

      await budgets.upsert(
        categoryId: comida.id,
        month: month,
        limitCents: 20000,
      );
      await budgets.deleteForCategory(comida.id, month);

      expect(await budgets.getForCategory(comida.id, month), isNull);
    });

    test('guarda las marcas de notificación de los umbrales', () async {
      final comida = await comidaCategory();
      final month = DateTime(2026, 11);

      await budgets.upsert(
        categoryId: comida.id,
        month: month,
        limitCents: 20000,
      );
      final budget = await budgets.getForCategory(comida.id, month);

      expect(budget!.alerted80, isFalse);
      expect(budget.alerted100, isFalse);

      await budgets.setAlertFlags(budget.id, alerted80: true);

      final updated = await budgets.getForCategory(comida.id, month);
      expect(updated!.alerted80, isTrue);
      expect(updated.alerted100, isFalse);
    });
  });
}
