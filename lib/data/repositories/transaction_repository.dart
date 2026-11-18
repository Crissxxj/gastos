import 'package:cloud_firestore/cloud_firestore.dart' as fs;

import '../../core/constants.dart';
import '../models.dart';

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
  final String? categoryId;
  final String? noteQuery;

  TransactionFilter copyWith({
    TransactionType? type,
    String? categoryId,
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

  final String id;

  @override
  String toString() => 'No existe el movimiento con id $id';
}

/// Acceso a los movimientos (§6).
///
/// La interfaz permite sustituir la implementación por un doble de prueba
/// (los datos reales viven en Firestore: `users/{uid}/transactions`).
abstract class TransactionRepository {
  /// Movimientos de un mes, ordenados por fecha descendente.
  ///
  /// [filter] permite filtrar por tipo, categoría y texto de la nota.
  Stream<List<Transaction>> watchMonth(
    DateTime month, {
    TransactionFilter filter = const TransactionFilter(),
  });

  /// Total de ingresos y gastos de un mes, en tiempo real.
  Stream<MonthTotals> watchMonthTotals(DateTime month);

  /// Total de ingresos y gastos de un mes (consulta puntual).
  Future<MonthTotals> getMonthTotals(DateTime month);

  /// Total de gastos por categoría de un mes (gráfico circular).
  Future<Map<String, int>> getSpendingByCategory(DateTime month);

  /// Gasto por categoría de un mes, en tiempo real (§7.4).
  Stream<Map<String, int>> watchSpendingByCategory(DateTime month);

  /// Totales por mes de los últimos [count] meses (gráfico de barras).
  ///
  /// El rango va desde el mes de referencia hacia atrás e incluye el propio
  /// mes de referencia. Los meses sin movimientos se devuelven con total 0.
  Future<List<MonthlyTotals>> getLastMonthsTotals(
    DateTime referenceMonth, {
    int count = AppConstants.statsMonths,
  });

  /// Totales por mes de los últimos [count] meses, en tiempo real.
  Stream<List<MonthlyTotals>> watchLastMonthsTotals(
    DateTime referenceMonth, {
    int count = AppConstants.statsMonths,
  });

  /// Gasto acumulado de una categoría en un mes (progreso del presupuesto).
  Future<int> getCategorySpending(String categoryId, DateTime month);

  /// Todos los movimientos, del más antiguo al más reciente (exportación CSV).
  Future<List<Transaction>> getAll();

  /// Un movimiento concreto, o `null` si no existe.
  Future<Transaction?> getById(String id);

  /// Inserta un movimiento y devuelve su id.
  Future<String> create({
    required int amountCents,
    required TransactionType type,
    required String categoryId,
    required DateTime date,
    String? note,
  });

  /// Actualiza un movimiento.
  Future<void> update({
    required String id,
    required int amountCents,
    required TransactionType type,
    required String categoryId,
    required DateTime date,
    String? note,
  });

  /// Elimina un movimiento.
  Future<void> delete(String id);

  /// Elimina todos los movimientos (borrado de datos, §7.7).
  Future<void> deleteAll();

  /// Reinserta un movimiento eliminado (usado por el "deshacer" del historial).
  Future<String> restore({
    required int amountCents,
    required TransactionType type,
    required String categoryId,
    required DateTime date,
    String? note,
  });

  /// Rango [inicio, fin) del mes al que pertenece [date].
  static (DateTime, DateTime) monthRange(DateTime date) {
    final start = DateTime(date.year, date.month);
    final end = DateTime(date.year, date.month + 1);
    return (start, end);
  }

  /// Normaliza una fecha a la medianoche local del día.
  static DateTime normalizeDate(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}

/// Implementación sobre Firestore (Fase 9).
///
/// Los meses tienen pocos documentos, así que los totales y filtros se
/// calculan **en el cliente** a partir de la consulta del rango: así funciona
/// igual con o sin conexión (la caché offline de Firestore también sirve las
/// `snapshots()` sin internet) y toda la aritmética queda testeable.
class FirestoreTransactionRepository implements TransactionRepository {
  FirestoreTransactionRepository({required this.db, required this.userId});

  final fs.FirebaseFirestore db;
  final String userId;

  fs.CollectionReference<Map<String, Object?>> get _collection =>
      db.collection('users').doc(userId).collection('transactions');

  /// Movimientos del rango [start, end) como stream.
  Stream<List<Transaction>> _watchRange(DateTime start, DateTime end) {
    return _collection
        .where('date', isGreaterThanOrEqualTo: start.millisecondsSinceEpoch)
        .where('date', isLessThan: end.millisecondsSinceEpoch)
        .snapshots()
        .map((snapshot) {
          final list = [
            for (final doc in snapshot.docs)
              Transaction.fromMap(doc.id, doc.data()),
          ];
          // Orden por fecha descendente y, a igualdad, por id: estable aunque
          // lleguen en cualquier orden.
          list.sort((a, b) {
            final byDate = b.date.compareTo(a.date);
            return byDate != 0 ? byDate : b.id.compareTo(a.id);
          });
          return list;
        });
  }

  @override
  Stream<List<Transaction>> watchMonth(
    DateTime month, {
    TransactionFilter filter = const TransactionFilter(),
  }) {
    final (start, end) = TransactionRepository.monthRange(month);
    return _watchRange(start, end).map(
      (movements) => _applyFilter(movements, filter),
    );
  }

  /// Filtros del historial aplicados en memoria (§7.3).
  static List<Transaction> _applyFilter(
    List<Transaction> movements,
    TransactionFilter filter,
  ) {
    final note = filter.noteQuery?.trim().toLowerCase();
    return [
      for (final movement in movements)
        if (filter.type == null || movement.type == filter.type!.value)
          if (filter.categoryId == null ||
              movement.categoryId == filter.categoryId)
            if (note == null ||
                note.isEmpty ||
                (movement.note ?? '').toLowerCase().contains(note))
              movement,
    ];
  }

  @override
  Stream<MonthTotals> watchMonthTotals(DateTime month) {
    final (start, end) = TransactionRepository.monthRange(month);
    return _watchRange(start, end).map(_totalsFrom);
  }

  /// Totales de una lista de movimientos (pura, testeable).
  static MonthTotals _totalsFrom(List<Transaction> movements) {
    var income = 0;
    var expense = 0;
    for (final movement in movements) {
      if (movement.type == TransactionType.income.value) {
        income += movement.amountCents;
      } else {
        expense += movement.amountCents;
      }
    }
    return MonthTotals(incomeCents: income, expenseCents: expense);
  }

  @override
  Future<MonthTotals> getMonthTotals(DateTime month) =>
      watchMonthTotals(month).first;

  @override
  Future<Map<String, int>> getSpendingByCategory(DateTime month) =>
      watchSpendingByCategory(month).first;

  @override
  Stream<Map<String, int>> watchSpendingByCategory(DateTime month) {
    final (start, end) = TransactionRepository.monthRange(month);
    return _watchRange(start, end).map(_spendingFrom);
  }

  /// Gasto por categoría de una lista de movimientos (pura, testeable).
  static Map<String, int> _spendingFrom(List<Transaction> movements) {
    final spending = <String, int>{};
    for (final movement in movements) {
      if (movement.type != TransactionType.expense.value) continue;
      spending[movement.categoryId] =
          (spending[movement.categoryId] ?? 0) + movement.amountCents;
    }
    return spending;
  }

  @override
  Future<List<MonthlyTotals>> getLastMonthsTotals(
    DateTime referenceMonth, {
    int count = AppConstants.statsMonths,
  }) =>
      watchLastMonthsTotals(referenceMonth, count: count).first;

  @override
  Stream<List<MonthlyTotals>> watchLastMonthsTotals(
    DateTime referenceMonth, {
    int count = AppConstants.statsMonths,
  }) {
    final start = DateTime(
      referenceMonth.year,
      referenceMonth.month - (count - 1),
    );
    final end = DateTime(referenceMonth.year, referenceMonth.month + 1);

    return _watchRange(start, end).map(
      (movements) => _monthlyTotalsFrom(movements, referenceMonth, count),
    );
  }

  /// Agrupa los movimientos de los últimos [count] meses (pura, testeable).
  static List<MonthlyTotals> _monthlyTotalsFrom(
    List<Transaction> movements,
    DateTime referenceMonth,
    int count,
  ) {
    final byPeriod = <String, MonthlyTotals>{
      for (var i = count - 1; i >= 0; i--)
        _periodKey(DateTime(referenceMonth.year, referenceMonth.month - i)):
            MonthlyTotals(
              month: DateTime(
                referenceMonth.year,
                referenceMonth.month - i,
              ),
              incomeCents: 0,
              expenseCents: 0,
            ),
    };

    for (final movement in movements) {
      final current = byPeriod[_periodKey(movement.date)];
      if (current == null) continue;
      if (movement.type == TransactionType.income.value) {
        byPeriod[_periodKey(movement.date)] = MonthlyTotals(
          month: current.month,
          incomeCents: current.incomeCents + movement.amountCents,
          expenseCents: current.expenseCents,
        );
      } else {
        byPeriod[_periodKey(movement.date)] = MonthlyTotals(
          month: current.month,
          incomeCents: current.incomeCents,
          expenseCents: current.expenseCents + movement.amountCents,
        );
      }
    }

    return byPeriod.values.toList();
  }

  @override
  Future<int> getCategorySpending(String categoryId, DateTime month) async {
    final (start, end) = TransactionRepository.monthRange(month);
    final snapshot = await _collection
        .where('date', isGreaterThanOrEqualTo: start.millisecondsSinceEpoch)
        .where('date', isLessThan: end.millisecondsSinceEpoch)
        .get();
    var spent = 0;
    for (final doc in snapshot.docs) {
      final movement = Transaction.fromMap(doc.id, doc.data());
      if (movement.type != TransactionType.expense.value) continue;
      if (movement.categoryId != categoryId) continue;
      spent += movement.amountCents;
    }
    return spent;
  }

  @override
  Future<List<Transaction>> getAll() async {
    final snapshot = await _collection
        .orderBy('date')
        .get(const fs.GetOptions(source: fs.Source.serverAndCache));
    return [
      for (final doc in snapshot.docs) Transaction.fromMap(doc.id, doc.data()),
    ];
  }

  @override
  Future<Transaction?> getById(String id) async {
    final doc = await _collection.doc(id).get();
    if (!doc.exists) return null;
    return Transaction.fromMap(doc.id, doc.data()!);
  }

  @override
  Future<String> create({
    required int amountCents,
    required TransactionType type,
    required String categoryId,
    required DateTime date,
    String? note,
  }) async {
    if (amountCents <= 0) throw const InvalidAmountException();

    final doc = await _collection.add(_movementMap(
      amountCents: amountCents,
      type: type,
      categoryId: categoryId,
      date: date,
      note: note,
    ));
    return doc.id;
  }

  /// Mapa validado de un movimiento (validación compartida por
  /// [create], [update] y [restore]).
  static Map<String, Object?> _movementMap({
    required int amountCents,
    required TransactionType type,
    required String categoryId,
    required DateTime date,
    String? note,
  }) {
    if (amountCents <= 0) throw const InvalidAmountException();
    return {
      'amountCents': amountCents,
      'type': type.value,
      'categoryId': categoryId,
      'date': TransactionRepository.normalizeDate(date).millisecondsSinceEpoch,
      'note': _cleanNote(note),
    };
  }

  @override
  Future<void> update({
    required String id,
    required int amountCents,
    required TransactionType type,
    required String categoryId,
    required DateTime date,
    String? note,
  }) async {
    if (amountCents <= 0) throw const InvalidAmountException();

    await _collection.doc(id).update(_movementMap(
      amountCents: amountCents,
      type: type,
      categoryId: categoryId,
      date: date,
      note: note,
    ));
  }

  @override
  Future<void> delete(String id) async {
    await _collection.doc(id).delete();
  }

  @override
  Future<void> deleteAll() async {
    final snapshot = await _collection.get();
    final batch = db.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  @override
  Future<String> restore({
    required int amountCents,
    required TransactionType type,
    required String categoryId,
    required DateTime date,
    String? note,
  }) =>
      create(
        amountCents: amountCents,
        type: type,
        categoryId: categoryId,
        date: date,
        note: note,
      );

  /// Nota recortada y sin espacios (misma regla que antes, §7.2).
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
