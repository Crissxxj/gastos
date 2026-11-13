import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/budget_progress.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/data/database.dart';
import 'package:gastos/data/repositories/budget_repository.dart';
import 'package:gastos/data/repositories/category_repository.dart';
import 'package:gastos/data/repositories/transaction_repository.dart';
import 'package:gastos/providers/budget_providers.dart';

void main() {
  late AppDatabase db;
  late CategoryRepository categories;
  late TransactionRepository transactions;
  late BudgetRepository budgets;
  late BudgetAlertChecker checker;

  final month = DateTime(2026, 11);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    categories = CategoryRepository(db);
    transactions = TransactionRepository(db);
    budgets = BudgetRepository(db);
    checker = BudgetAlertChecker(
      budgets: budgets,
      transactions: transactions,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<Category> comidaCategory() async {
    final list = await categories.getByType(TransactionType.expense);
    return list.firstWhere((c) => c.name == 'Comida');
  }

  test('sin presupuesto no hay alerta', () async {
    final comida = await comidaCategory();
    await transactions.create(
      amountCents: 100000,
      type: TransactionType.expense,
      categoryId: comida.id,
      date: DateTime(2026, 11, 5),
    );

    final alert = await checker.check(categoryId: comida.id, month: month);

    expect(alert.hasAlert, isFalse);
    expect(alert.level, BudgetAlertLevel.none);
  });

  test('avisa al cruzar el 80 % del límite', () async {
    final comida = await comidaCategory();
    await budgets.upsert(
      categoryId: comida.id,
      month: month,
      limitCents: 10000,
    );
    await transactions.create(
      amountCents: 8500,
      type: TransactionType.expense,
      categoryId: comida.id,
      date: DateTime(2026, 11, 5),
    );

    final alert = await checker.check(categoryId: comida.id, month: month);

    expect(alert.level, BudgetAlertLevel.warning);
    expect(alert.spentCents, 8500);
    expect(alert.limitCents, 10000);
  });

  test('avisa del exceso al llegar al 100 % del límite', () async {
    final comida = await comidaCategory();
    await budgets.upsert(
      categoryId: comida.id,
      month: month,
      limitCents: 10000,
    );
    await transactions.create(
      amountCents: 12000,
      type: TransactionType.expense,
      categoryId: comida.id,
      date: DateTime(2026, 11, 5),
    );

    final alert = await checker.check(categoryId: comida.id, month: month);

    expect(alert.level, BudgetAlertLevel.exceeded);
    expect(alert.progress.isExceeded, isTrue);
  });

  test('no avisa por debajo del 80 % del límite', () async {
    final comida = await comidaCategory();
    await budgets.upsert(
      categoryId: comida.id,
      month: month,
      limitCents: 10000,
    );
    await transactions.create(
      amountCents: 7900,
      type: TransactionType.expense,
      categoryId: comida.id,
      date: DateTime(2026, 11, 5),
    );

    final alert = await checker.check(categoryId: comida.id, month: month);

    expect(alert.hasAlert, isFalse);
  });

  test('el presupuesto de otro mes no afecta al mes consultado', () async {
    final comida = await comidaCategory();
    await budgets.upsert(
      categoryId: comida.id,
      month: DateTime(2026, 10),
      limitCents: 10000,
    );
    await transactions.create(
      amountCents: 12000,
      type: TransactionType.expense,
      categoryId: comida.id,
      date: DateTime(2026, 11, 5),
    );

    final alert = await checker.check(categoryId: comida.id, month: month);

    expect(alert.hasAlert, isFalse);
  });
}
