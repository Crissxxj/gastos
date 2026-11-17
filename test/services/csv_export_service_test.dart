import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/core/formatters.dart';
import 'package:gastos/data/database.dart';
import 'package:gastos/data/repositories/category_repository.dart';
import 'package:gastos/data/repositories/transaction_repository.dart';
import 'package:gastos/services/csv_export_service.dart';

void main() {
  late AppDatabase db;
  late TransactionRepository transactions;
  late CategoryRepository categories;
  late CsvExportService service;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    transactions = TransactionRepository(db);
    categories = CategoryRepository(db);
    service = CsvExportService(
      transactions: transactions,
      categories: categories,
    );
  });

  tearDown(() async {
    // La moneda es global: se deja como estaba.
    Formatters.configureCurrency(
      symbol: AppConstants.defaultCurrencySymbol,
      decimals: 2,
      symbolAfter: false,
    );
    await db.close();
  });

  Future<int> categoryId(String name) async {
    final list = await categories.getByType(TransactionType.expense);
    return list.firstWhere((c) => c.name == name).id;
  }

  test('las filas tienen fecha, tipo, categoría, importe y nota', () async {
    final comida = await categoryId('Comida');
    await transactions.create(
      amountCents: 1234,
      type: TransactionType.expense,
      categoryId: comida,
      date: DateTime(2026, 11, 13),
      note: 'Almuerzo',
    );

    final rows = await service.buildRows();

    expect(rows, hasLength(1));
    expect(rows.single, ['13/11/2026', 'Gasto', 'Comida', r'$12,34', 'Almuerzo']);
  });

  test('los ingresos se exportan como Ingreso', () async {
    final mesada = (await categories.getByType(TransactionType.income))
        .firstWhere((c) => c.name == 'Mesada');

    await transactions.create(
      amountCents: 50000,
      type: TransactionType.income,
      categoryId: mesada.id,
      date: DateTime(2026, 11, 13),
    );

    final rows = await service.buildRows();

    expect(rows.single[1], 'Ingreso');
    expect(rows.single[4], '');
  });

  test('el CSV usa punto y coma y lleva el BOM', () {
    final csv = service.encode([
      ['Fecha', 'Tipo'],
      ['13/11/2026', 'Gasto'],
    ]);

    expect(csv.startsWith('\ufeff'), isTrue);
    expect(csv.contains('Fecha;Tipo'), isTrue);
    expect(csv.contains('13/11/2026;Gasto'), isTrue);
  });

  test('el importe usa la moneda configurada', () async {
    Formatters.configureCurrency(
      symbol: '€',
      decimals: 0,
      symbolAfter: false,
    );

    final comida = await categoryId('Comida');
    await transactions.create(
      amountCents: 1234,
      type: TransactionType.expense,
      categoryId: comida,
      date: DateTime(2026, 11, 13),
    );

    final rows = await service.buildRows();

    expect(rows.single[3], '€12');
  });

  test('sin movimientos el CSV solo tiene la cabecera', () {
    final csv = service.encode([]);

    expect(csv, contains('Fecha;Tipo;Categoría;Monto;Nota'));
  });
}
