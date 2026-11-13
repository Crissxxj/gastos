// `isNull` e `isNotNull` chocan con los de `package:matcher`.
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/data/database.dart';
import 'package:gastos/data/repositories/budget_repository.dart';
import 'package:gastos/data/repositories/category_repository.dart';
import 'package:gastos/data/repositories/transaction_repository.dart';

/// Base de datos en memoria compartida por los tests de repositorios.
AppDatabase createTestDatabase() => AppDatabase(NativeDatabase.memory());

void main() {
  late AppDatabase db;
  late CategoryRepository categories;
  late TransactionRepository transactions;
  late BudgetRepository budgets;

  setUp(() {
    db = createTestDatabase();
    categories = CategoryRepository(db);
    transactions = TransactionRepository(db);
    budgets = BudgetRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Categorías por defecto', () {
    test('se insertan 8 de gasto y 4 de ingreso al crear la base', () async {
      final expense = await categories.getByType(TransactionType.expense);
      final income = await categories.getByType(TransactionType.income);

      expect(expense.length, 8);
      expect(income.length, 4);
      expect(expense.every((c) => c.isDefault), isTrue);
      expect(income.every((c) => c.isDefault), isTrue);
    });

    test('cada tipo tiene su propia categoría "Otros"', () async {
      final expenseOther = await categories.findOther(TransactionType.expense);
      final incomeOther = await categories.findOther(TransactionType.income);

      expect(expenseOther, isNotNull);
      expect(incomeOther, isNotNull);
      expect(expenseOther!.id, isNot(incomeOther!.id));
      expect(expenseOther.type, TransactionType.expense.value);
      expect(incomeOther.type, TransactionType.income.value);
    });

    test('los iconos por defecto se pueden resolver desde el codePoint', () async {
      final expense = await categories.getByType(TransactionType.expense);

      for (final category in expense) {
        expect(
          CategoryVisuals.iconFromCode(category.iconCode).codePoint,
          category.iconCode,
          reason: 'El icono de "${category.name}" debería estar en el set',
        );
      }
    });
  });

  group('CRUD de categorías', () {
    test('crea una categoría nueva', () async {
      final id = await categories.create(
        name: 'Mascotas',
        iconCode: Icons.pets.codePoint,
        colorValue: CategoryVisuals.colorToValue(CategoryVisuals.colorPalette[0]),
        type: TransactionType.expense,
      );

      final created = await categories.getById(id);
      expect(created?.name, 'Mascotas');
      expect(created?.type, TransactionType.expense.value);
      expect(created?.isDefault, isFalse);
    });

    test('no permite dos categorías con el mismo nombre en el mismo tipo', () async {
      await categories.create(
        name: 'Mascotas',
        iconCode: Icons.pets.codePoint,
        colorValue: 0,
        type: TransactionType.expense,
      );

      expect(
        () => categories.create(
          name: 'mascotas',
          iconCode: Icons.pets.codePoint,
          colorValue: 0,
          type: TransactionType.expense,
        ),
        throwsA(isA<DuplicateCategoryException>()),
      );
    });

    test('el mismo nombre sí puede existir en otro tipo', () async {
      await categories.create(
        name: 'Mascotas',
        iconCode: Icons.pets.codePoint,
        colorValue: 0,
        type: TransactionType.expense,
      );
      await categories.create(
        name: 'Mascotas',
        iconCode: Icons.pets.codePoint,
        colorValue: 0,
        type: TransactionType.income,
      );

      expect((await categories.getByType(TransactionType.income)).length, 5);
    });

    test('actualiza nombre, icono y color', () async {
      final id = await categories.create(
        name: 'Mascotas',
        iconCode: Icons.pets.codePoint,
        colorValue: 0,
        type: TransactionType.expense,
      );

      await categories.update(
        id: id,
        name: 'Animales',
        iconCode: Icons.home.codePoint,
        colorValue: 123,
      );

      final updated = await categories.getById(id);
      expect(updated?.name, 'Animales');
      expect(updated?.iconCode, Icons.home.codePoint);
      expect(updated?.colorValue, 123);
    });

    test('no permite eliminar la categoría "Otros"', () async {
      final other = await categories.findOther(TransactionType.expense);

      expect(
        () => categories.delete(other!.id),
        throwsA(isA<ProtectedCategoryException>()),
      );
    });

    test('al borrar una categoría, sus movimientos pasan a "Otros" y sus presupuestos se borran', () async {
      final comida = (await categories.getByType(TransactionType.expense))
          .firstWhere((c) => c.name == 'Comida');
      final other = await categories.findOther(TransactionType.expense);
      final month = DateTime(2026, 11);

      await transactions.create(
        amountCents: 1500,
        type: TransactionType.expense,
        categoryId: comida.id,
        date: DateTime(2026, 11, 5),
        note: 'Almuerzo',
      );
      await budgets.upsert(
        categoryId: comida.id,
        month: month,
        limitCents: 20000,
      );

      await categories.delete(comida.id);

      final movimientos = await transactions.watchMonth(month).first;
      expect(movimientos.single.categoryId, other!.id);
      expect(await budgets.getForCategory(comida.id, month), isNull);
    });

    test('las claves foráneas están activadas', () async {
      expect(
        () => transactions.create(
          amountCents: 100,
          type: TransactionType.expense,
          categoryId: 999999,
          date: DateTime(2026, 11, 5),
        ),
        throwsA(isA<SqliteException>()),
      );
    });
  });
}
