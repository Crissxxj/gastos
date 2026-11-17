import 'dart:io';

import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../data/repositories/category_repository.dart';
import '../data/repositories/transaction_repository.dart';

/// Exporta todo el histórico a un archivo CSV (§7.7).
///
/// El archivo usa separador `;` y **UTF-8 con BOM**: es lo que espera Excel
/// en español, que si no rompe los acentos (ver NOTAS.md §4).
class CsvExportService {
  CsvExportService({
    required this.transactions,
    required this.categories,
  });

  final TransactionRepository transactions;
  final CategoryRepository categories;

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
  Future<List<List<String>>> buildRows() async {
    final movements = await transactions.getAll();
    final all = await categories.getAll();
    final names = {for (final category in all) category.id: category.name};

    return [
      for (final movement in movements)
        [
          Formatters.shortDate(movement.date),
          movement.type == TransactionType.income.value ? 'Ingreso' : 'Gasto',
          names[movement.categoryId] ?? 'Otros',
          Formatters.money(movement.amountCents),
          movement.note ?? '',
        ],
    ];
  }
}
