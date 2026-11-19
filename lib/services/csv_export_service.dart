import 'dart:io';

import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';

import '../core/cloud_async.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../data/repositories/budget_repository.dart';
import '../data/repositories/category_repository.dart';
import '../data/repositories/transaction_repository.dart';

/// Exporta todo el histórico a un archivo CSV (§7.7).
///
/// El archivo usa separador `;` y **UTF-8 con BOM**: es lo que espera Excel
/// en español, que si no rompe los acentos (ver NOTAS.md §4).
///
/// Además de los movimientos incluye los **presupuestos**, para que el CSV
/// sirva de respaldo completo (NOTAS.md §10). Las filas de presupuesto usan
/// el mismo esquema: la fecha es el mes en formato `MM/yyyy` y el tipo es
/// `Presupuesto`.
class CsvExportService {
  CsvExportService({
    required this.transactions,
    required this.categories,
    required this.budgets,
  });

  final TransactionRepository transactions;
  final CategoryRepository categories;
  final BudgetRepository budgets;

  /// Nombre del archivo generado.
  static const String fileName = 'gastos.csv';

  /// Cabecera del CSV.
  static const List<String> headers = [
    'Fecha',
    'Tipo',
    'Categoría',
    'Monto',
    'Nota',
  ];

  /// Genera el CSV y escribe el archivo en el directorio temporal.
  Future<File> export() async {
    final rows = await buildRows();
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}${Platform.pathSeparator}$fileName');

    await file.writeAsString(encode(rows), flush: true);

    return file;
  }

  /// Texto del CSV: cabecera + filas, con separador `;` y BOM UTF-8.
  String encode(List<List<String>> rows) {
    // `addBom: true` añade el BOM UTF-8 al principio del archivo.
    final csv = Csv(fieldDelimiter: ';', addBom: true);
    return csv.encode([headers, ...rows]);
  }

  /// Filas del CSV (sin la cabecera), en orden cronológico.
  ///
  /// Los movimientos van primero y, al final, los presupuestos de todos los
  /// meses que tengan uno.
  Future<List<List<String>>> buildRows() async {
    // Con timeout: si el servidor no contesta, el usuario recibe un error
    // claro en vez de quedarse esperando (Fase 11).
    final movements = await withTimeout(transactions.getAll());
    final all = await withTimeout(categories.getAll());
    final names = {for (final category in all) category.id: category.name};

    final rows = [
      for (final movement in movements)
        [
          Formatters.shortDate(movement.date),
          movement.type == TransactionType.income.value ? 'Ingreso' : 'Gasto',
          names[movement.categoryId] ?? 'Otros',
          Formatters.money(movement.amountCents),
          movement.note ?? '',
        ],
    ];

    for (final budget in await withTimeout(budgets.getAll())) {
      rows.add([
        _monthKey(budget.year, budget.month),
        'Presupuesto',
        names[budget.categoryId] ?? 'Otros',
        Formatters.money(budget.limitCents),
        '',
      ]);
    }

    return rows;
  }

  /// Mes de un presupuesto en formato `MM/yyyy`.
  static String _monthKey(int year, int month) =>
      '${month.toString().padLeft(2, '0')}/$year';
}
