import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/data/database.dart';
import 'package:gastos/data/repositories/budget_repository.dart';
import 'package:gastos/data/repositories/category_repository.dart';
import 'package:gastos/data/repositories/transaction_repository.dart';
import 'package:gastos/services/data_reset_service.dart';

void main() {
  late AppDatabase db;
  late TransactionRepository transactions;
  late BudgetRepository budgets;
  late CategoryRepository categories;
  late DataResetService service;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    transactions = TransactionRepository(db);
    budgets = BudgetRepository(db);
    categories = CategoryRepository(db);
    service = DataResetService(
      transactions: transactions,
      budgets: budgets,
      categories: categories,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> categoryId(String name) async {
    final list = await categories.getByType(TransactionType.expense);
    return list.firstWhere((c) => c.name == name).id;
  }

  test('borra los movimientos y los presupuestos', () async {
    final comida = await categoryId('Comida');
    await transactions.create(
      amountCents: 1000,
      type: TransactionType.expense,
      categoryId: comida,
      date: DateTime(2026, 11, 5),
    );
    await budgets.upsert(
      categoryId: comida,
      month: DateTime(2026, 11),
      limitCents: 10000,
    );

    await service.reset();

    expect(await transactions.getAll(), isEmpty);
    expect(await budgets.getForCategory(comida, DateTime(2026, 11)), isNull);
  });

  test('restaura las categorías por defecto y quita las creadas', () async {
    final id = await categories.create(
      name: 'Mascotas',
      iconCode: 1234,
      colorValue: 0,
      type: TransactionType.expense,
    );

    await service.reset();

    final all = await categories.getAll();
    expect(all, hasLength(12));
    expect(all.map((c) => c.name), isNot(contains('Mascotas')));
    expect(await categories.getById(id), isNull);
  });

  test('las categorías por defecto vuelven a estar protegidas', () async {
    await service.reset();

    final other = await categories.findOther(TransactionType.expense);
    expect(other, isNotNull);
    expect(other!.isDefault, isTrue);
  });

  test('los movimientos también se borran (no se reasignan)', () async {
    final id = await categories.create(
      name: 'Mascotas',
      iconCode: 1234,
      colorValue: 0,
      type: TransactionType.expense,
    );
    await transactions.create(
      amountCents: 1000,
      type: TransactionType.expense,
      categoryId: id,
      date: DateTime(2026, 11, 5),
    );

    await service.reset();

    // "Borrar todos los datos" elimina también los movimientos (NOTAS.md §4).
    expect(await transactions.getAll(), isEmpty);
    final all = await categories.getAll();
    expect(all, hasLength(12));
  });
}
