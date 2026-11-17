import 'package:drift/drift.dart';

import '../../core/constants.dart';
import '../database.dart';

/// Totales de ingresos y gastos de un mes.
class MonthTotals {
  const MonthTotals({
    required this.incomeCents,
    required this.expenseCents,
  });

  final int incomeCents;
  final int expenseCents;

  /// Balance del mes (ingresos - gastos).
  int get balanceCents => incomeCents - expenseCents;
}

/// Totales de un mes concreto, para el gráfico de barras (§7.4).
class MonthlyTotals {
  const MonthlyTotals({
    required this.month,
    required this.incomeCents,
    required this.expenseCents,
  });

  final DateTime month;
  final int incomeCents;
  final int expenseCents;

  int get balanceCents => incomeCents - expenseCents;
}

/// Filtros opcionales del historial (§7.3).
class TransactionFilter {
  const TransactionFilter({this.type, this.categoryId, this.noteQuery});

  final TransactionType? type;
  final int? categoryId;
  final String? noteQuery;

  TransactionFilter copyWith({
    TransactionType? type,
    int? categoryId,
    String? noteQuery,
    bool clearType = false,
    bool clearCategory = false,
    bool clearNote = false,
  }) => TransactionFilter(
    type: clearType ? null : (type ?? this.type),
    categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
    noteQuery: clearNote ? null : (noteQuery ?? this.noteQuery),
  );

  @override
  bool operator ==(Object other) =>
      other is TransactionFilter &&
      other.type == type &&
      other.categoryId == categoryId &&
      other.noteQuery == noteQuery;

  @override
  int get hashCode => Object.hash(type, categoryId, noteQuery);
}

/// El monto debe ser mayor que cero (§7.2).
class InvalidAmountException implements Exception {
  const InvalidAmountException();

  @override
  String toString() => 'El monto debe ser mayor que cero';
}

/// El movimiento no existe.
class TransactionNotFoundException implements Exception {
  const TransactionNotFoundException(this.id);

  final int id;

  @override
  String toString() => 'No existe el movimiento con id $id';
}

/// Acceso a los movimientos (§6).
class TransactionRepository {
  TransactionRepository(this._db);

  final AppDatabase _db;

  /// Movimientos de un mes, ordenados por fecha descendente.
  ///
  /// [filter] permite filtrar por tipo, categoría y texto de la nota.
  Stream<List<Transaction>> watchMonth(
    DateTime month, {
    TransactionFilter filter = const TransactionFilter(),
  }) {
    final (start, end) = monthRange(month);

    final query = _db.select(_db.transactions)
      ..where(
        (t) =>
            t.date.isBiggerOrEqualValue(start) &
            t.date.isSmallerThanValue(end),
      );

    final type = filter.type;
    if (type != null) {
      query.where((t) => t.type.equals(type.value));
    }

    final categoryId = filter.categoryId;
    if (categoryId != null) {
      query.where((t) => t.categoryId.equals(categoryId));
    }

    final note = filter.noteQuery?.trim();
    if (note != null && note.isNotEmpty) {
      query.where((t) => t.note.lower().like(_likePattern(note), escapeChar: r'\'));
    }

    query.orderBy([
      (t) => OrderingTerm.desc(t.date),
      (t) => OrderingTerm.desc(t.id),
    ]);

    return query.watch();
  }

  /// Total de ingresos y gastos de un mes, en tiempo real.
  Stream<MonthTotals> watchMonthTotals(DateTime month) {
    final (start, end) = monthRange(month);

    final income = _db.transactions.amountCents.sum(
      filter: _db.transactions.type.equals(TransactionType.income.value),
    );
    final expense = _db.transactions.amountCents.sum(
      filter: _db.transactions.type.equals(TransactionType.expense.value),
    );

    final query = _db.selectOnly(_db.transactions)
      ..addColumns([income, expense])
      ..where(
        _db.transactions.date.isBiggerOrEqualValue(start) &
            _db.transactions.date.isSmallerThanValue(end),
      );

    return query.watchSingle().map(
      (row) => MonthTotals(
        incomeCents: row.read(income) ?? 0,
        expenseCents: row.read(expense) ?? 0,
      ),
    );
  }

  /// Totales de ingresos y gastos de un mes (consulta puntual).
  Future<MonthTotals> getMonthTotals(DateTime month) async {
    final totals = await watchMonthTotals(month).first;
    return totals;
  }

  /// Total de gastos por categoría de un mes (gráfico circular).
  Future<Map<int, int>> getSpendingByCategory(DateTime month) async {
    return watchSpendingByCategory(month).first;
  }

  /// Gasto por categoría de un mes, en tiempo real.
  ///
  /// Es la versión en streaming de [getSpendingByCategory]: la pantalla de
  /// estadísticas se refresca sola cuando se añade o se borra un movimiento.
  Stream<Map<int, int>> watchSpendingByCategory(DateTime month) {
    final (start, end) = monthRange(month);
    final sum = _db.transactions.amountCents.sum();

    final query = _db.selectOnly(_db.transactions)
      ..addColumns([_db.transactions.categoryId, sum])
      ..where(
        _db.transactions.date.isBiggerOrEqualValue(start) &
            _db.transactions.date.isSmallerThanValue(end) &
            _db.transactions.type.equals(TransactionType.expense.value),
      )
      ..groupBy([_db.transactions.categoryId]);

    return query.watch().map((rows) {
      return {
        for (final row in rows)
          row.read(_db.transactions.categoryId)!: row.read(sum) ?? 0,
      };
    });
  }

  /// Totales por mes de los últimos [count] meses (gráfico de barras).
  ///
  /// El rango va desde el mes de referencia hacia atrás e incluye el propio mes
  /// de referencia. Los meses sin movimientos se devuelven con total 0.
  Future<List<MonthlyTotals>> getLastMonthsTotals(
    DateTime referenceMonth, {
    int count = AppConstants.statsMonths,
  }) async {
    return watchLastMonthsTotals(referenceMonth, count: count).first;
  }

  /// Totales por mes de los últimos [count] meses, en tiempo real.
  Stream<List<MonthlyTotals>> watchLastMonthsTotals(
    DateTime referenceMonth, {
    int count = AppConstants.statsMonths,
  }) {
    final start = DateTime(referenceMonth.year, referenceMonth.month - (count - 1));
    final end = DateTime(referenceMonth.year, referenceMonth.month + 1);

    // `date` se guarda como unix epoch en segundos: se convierte a hora local
    // antes de agrupar por mes para no desplazar los meses por zona horaria.
    // Ojo: drift convierte los nombres de columna a snake_case (`amount_cents`).
    final query = _db.customSelect(
      "SELECT strftime('%Y-%m', datetime(date, 'unixepoch', 'localtime')) "
      "AS period, type AS type, SUM(amount_cents) AS total "
      'FROM transactions '
      'WHERE date >= ? AND date < ? '
      'GROUP BY period, type',
      variables: [
        Variable.withDateTime(start),
        Variable.withDateTime(end),
      ],
      readsFrom: {_db.transactions},
    );

    return query.watch().map((rows) {
      final byPeriod = <String, MonthlyTotals>{};
      for (var i = count - 1; i >= 0; i--) {
        final month = DateTime(referenceMonth.year, referenceMonth.month - i);
        byPeriod[_periodKey(month)] = MonthlyTotals(
          month: month,
          incomeCents: 0,
          expenseCents: 0,
        );
      }

      for (final row in rows) {
        final period = row.read<String>('period');
        final type = row.read<String>('type');
        final total = row.read<int>('total');
        final current = byPeriod[period];
        if (current == null) continue;

        byPeriod[period] = type == TransactionType.income.value
            ? MonthlyTotals(
                month: current.month,
                incomeCents: total,
                expenseCents: current.expenseCents,
              )
            : MonthlyTotals(
                month: current.month,
                incomeCents: current.incomeCents,
                expenseCents: total,
              );
      }

      return byPeriod.values.toList();
    });
  }

  /// Gasto acumulado de una categoría en un mes (progreso del presupuesto).
  Future<int> getCategorySpending(int categoryId, DateTime month) async {
    final (start, end) = monthRange(month);
    final sum = _db.transactions.amountCents.sum();

    final query = _db.selectOnly(_db.transactions)
      ..addColumns([sum])
      ..where(
        _db.transactions.date.isBiggerOrEqualValue(start) &
            _db.transactions.date.isSmallerThanValue(end) &
            _db.transactions.type.equals(TransactionType.expense.value) &
            _db.transactions.categoryId.equals(categoryId),
      );

    final row = await query.getSingle();
    return row.read(sum) ?? 0;
  }

  /// Todos los movimientos, del más antiguo al más reciente (exportación CSV).
  Future<List<Transaction>> getAll() =>
      (_db.select(_db.transactions)
            ..orderBy([
              (t) => OrderingTerm.asc(t.date),
              (t) => OrderingTerm.asc(t.id),
            ]))
          .get();

  /// Un movimiento concreto, o `null` si no existe.
  Future<Transaction?> getById(int id) =>
      (_db.select(_db.transactions)..where((t) => t.id.equals(id)))
          .getSingleOrNull();

  /// Inserta un movimiento y devuelve su id.
  Future<int> create({
    required int amountCents,
    required TransactionType type,
    required int categoryId,
    required DateTime date,
    String? note,
  }) async {
    if (amountCents <= 0) throw const InvalidAmountException();

    return _db.into(_db.transactions).insert(
      TransactionsCompanion.insert(
        amountCents: amountCents,
        type: type.value,
        categoryId: categoryId,
        date: normalizeDate(date),
        note: Value(_cleanNote(note)),
      ),
    );
  }

  /// Actualiza un movimiento.
  Future<void> update({
    required int id,
    required int amountCents,
    required TransactionType type,
    required int categoryId,
    required DateTime date,
    String? note,
  }) async {
    if (amountCents <= 0) throw const InvalidAmountException();

    final updated = await (_db.update(_db.transactions)
          ..where((t) => t.id.equals(id)))
        .write(
          TransactionsCompanion(
            amountCents: Value(amountCents),
            type: Value(type.value),
            categoryId: Value(categoryId),
            date: Value(normalizeDate(date)),
            note: Value(_cleanNote(note)),
          ),
        );

    if (updated == 0) throw TransactionNotFoundException(id);
  }

  /// Elimina un movimiento.
  Future<void> delete(int id) async {
    final deleted = await (_db.delete(_db.transactions)
          ..where((t) => t.id.equals(id)))
        .go();
    if (deleted == 0) throw TransactionNotFoundException(id);
  }

  /// Elimina todos los movimientos (borrado de datos, §7.7).
  Future<void> deleteAll() async {
    await _db.delete(_db.transactions).go();
  }

  /// Reinserta un movimiento eliminado (usado por el "deshacer" del historial).
  Future<int> restore({
    required int amountCents,
    required TransactionType type,
    required int categoryId,
    required DateTime date,
    String? note,
  }) => create(
    amountCents: amountCents,
    type: type,
    categoryId: categoryId,
    date: date,
    note: note,
  );

  /// Rango [inicio, fin) del mes al que pertenece [date].
  static (DateTime, DateTime) monthRange(DateTime date) {
    final start = DateTime(date.year, date.month);
    final end = DateTime(date.year, date.month + 1);
    return (start, end);
  }

  /// Normaliza una fecha a la medianoche local del día.
  static DateTime normalizeDate(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// Patrón `LIKE` con los comodines escapados.
  static String _likePattern(String input) {
    final escaped = input
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    return '%$escaped%';
  }

  static String? _cleanNote(String? note) {
    final trimmed = note?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed.length > AppConstants.maxNoteLength
        ? trimmed.substring(0, AppConstants.maxNoteLength)
        : trimmed;
  }

  static String _periodKey(DateTime month) =>
      '${month.year}-${month.month.toString().padLeft(2, '0')}';
}
