import 'package:drift/drift.dart';

import '../database.dart';

/// El límite del presupuesto debe ser mayor que cero.
class InvalidBudgetLimitException implements Exception {
  const InvalidBudgetLimitException();

  @override
  String toString() => 'El límite del presupuesto debe ser mayor que cero';
}

/// Acceso a los presupuestos (§6).
class BudgetRepository {
  BudgetRepository(this._db);

  final AppDatabase _db;

  /// Todos los presupuestos, ordenados por mes.
  ///
  /// Se usa al exportar el histórico a CSV (§7.7).
  Future<List<Budget>> getAll() async {
    final rows = await (_db.select(_db.budgets)
          ..orderBy([
            (b) => OrderingTerm.asc(b.year),
            (b) => OrderingTerm.asc(b.month),
            (b) => OrderingTerm.asc(b.categoryId),
          ]))
        .get();
    return rows;
  }

  /// Presupuestos de un mes.
  Stream<List<Budget>> watchMonth(DateTime month) =>
      (_db.select(_db.budgets)
            ..where(
              (b) => b.year.equals(month.year) & b.month.equals(month.month),
            )
            ..orderBy([(b) => OrderingTerm.asc(b.categoryId)]))
          .watch();

  /// Presupuesto de una categoría en un mes, si existe.
  Future<Budget?> getForCategory(int categoryId, DateTime month) =>
      (_db.select(_db.budgets)
            ..where(
              (b) =>
                  b.categoryId.equals(categoryId) &
                  b.year.equals(month.year) &
                  b.month.equals(month.month),
            ))
          .getSingleOrNull();

  /// Crea o actualiza el límite de una categoría para el mes dado.
  ///
  /// La combinación (categoría, año, mes) es única: si ya existe un límite se
  /// actualiza en el sitio.
  Future<void> upsert({
    required int categoryId,
    required DateTime month,
    required int limitCents,
  }) async {
    if (limitCents <= 0) throw const InvalidBudgetLimitException();

    final updated = await (_db.update(_db.budgets)
          ..where(
            (b) =>
                b.categoryId.equals(categoryId) &
                b.year.equals(month.year) &
                b.month.equals(month.month),
          ))
        .write(BudgetsCompanion(limitCents: Value(limitCents)));

    if (updated == 0) {
      await _db.into(_db.budgets).insert(
        BudgetsCompanion.insert(
          categoryId: categoryId,
          limitCents: limitCents,
          year: month.year,
          month: month.month,
        ),
      );
    }
  }

  /// Elimina el límite de una categoría en un mes.
  Future<void> deleteForCategory(int categoryId, DateTime month) async {
    await (_db.delete(_db.budgets)
          ..where(
            (b) =>
                b.categoryId.equals(categoryId) &
                b.year.equals(month.year) &
                b.month.equals(month.month),
          ))
        .go();
  }

  /// Elimina todos los presupuestos (borrado de datos, §7.7).
  Future<void> deleteAll() async {
    await _db.delete(_db.budgets).go();
  }

  /// Marca qué umbrales ya fueron notificados (§7.5).
  ///
  /// Evita repetir la notificación del 80 % o del 100 % en cada nuevo gasto.
  Future<void> setAlertFlags(
    int budgetId, {
    bool? alerted80,
    bool? alerted100,
  }) async {
    await (_db.update(_db.budgets)..where((b) => b.id.equals(budgetId))).write(
      BudgetsCompanion(
        alerted80: alerted80 == null
            ? const Value.absent()
            : Value(alerted80),
        alerted100: alerted100 == null
            ? const Value.absent()
            : Value(alerted100),
      ),
    );
  }
}
