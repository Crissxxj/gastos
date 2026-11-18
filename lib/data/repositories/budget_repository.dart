import 'package:cloud_firestore/cloud_firestore.dart';

import '../models.dart';

/// El límite del presupuesto debe ser mayor que cero.
class InvalidBudgetLimitException implements Exception {
  const InvalidBudgetLimitException();

  @override
  String toString() => 'El límite del presupuesto debe ser mayor que cero';
}

/// Acceso a los presupuestos (§6).
///
/// La interfaz permite sustituir la implementación por un doble de prueba
/// (los datos reales viven en Firestore: `users/{uid}/budgets`).
abstract class BudgetRepository {
  /// Todos los presupuestos, ordenados por mes.
  ///
  /// Se usa al exportar el histórico a CSV (§7.7).
  Future<List<Budget>> getAll();

  /// Presupuestos de un mes.
  Stream<List<Budget>> watchMonth(DateTime month);

  /// Presupuesto de una categoría en un mes, si existe.
  Future<Budget?> getForCategory(String categoryId, DateTime month);

  /// Crea o actualiza el límite de una categoría para el mes dado.
  ///
  /// La combinación (categoría, año, mes) es única: si ya existe un límite se
  /// actualiza en el sitio.
  Future<void> upsert({
    required String categoryId,
    required DateTime month,
    required int limitCents,
  });

  /// Elimina el límite de una categoría en un mes.
  Future<void> deleteForCategory(String categoryId, DateTime month);

  /// Elimina todos los presupuestos (borrado de datos, §7.7).
  Future<void> deleteAll();

  /// Marca qué umbrales ya fueron notificados (§7.5).
  ///
  /// Evita repetir la notificación del 80 % o del 100 % en cada nuevo gasto.
  Future<void> setAlertFlags(
    String budgetId, {
    bool? alerted80,
    bool? alerted100,
  });
}

/// Implementación sobre Firestore (Fase 9).
///
/// El id del documento es determinista (`Budget.docId`): un mismo presupuesto
/// no puede duplicarse aunque se toque desde dos dispositivos.
class FirestoreBudgetRepository implements BudgetRepository {
  FirestoreBudgetRepository({required this.db, required this.userId});

  final FirebaseFirestore db;
  final String userId;

  CollectionReference<Map<String, Object?>> get _collection =>
      db.collection('users').doc(userId).collection('budgets');

  @override
  Future<List<Budget>> getAll() async {
    final snapshot = await _collection.orderBy('year').orderBy('month').get();
    return [
      for (final doc in snapshot.docs) Budget.fromMap(doc.id, doc.data()),
    ];
  }

  @override
  Stream<List<Budget>> watchMonth(DateTime month) => _collection
      .where('year', isEqualTo: month.year)
      .where('month', isEqualTo: month.month)
      .snapshots()
      .map((snapshot) {
        final budgets = [
          for (final doc in snapshot.docs) Budget.fromMap(doc.id, doc.data()),
        ];
        // Orden por categoría: igual que lo hacía la base local (§6).
        budgets.sort((a, b) => a.categoryId.compareTo(b.categoryId));
        return budgets;
      });

  @override
  Future<Budget?> getForCategory(String categoryId, DateTime month) async {
    final doc = await _collection
        .doc(Budget.docId(categoryId, month.year, month.month))
        .get();
    if (!doc.exists) return null;
    return Budget.fromMap(doc.id, doc.data()!);
  }

  @override
  Future<void> upsert({
    required String categoryId,
    required DateTime month,
    required int limitCents,
  }) async {
    if (limitCents <= 0) throw const InvalidBudgetLimitException();

    await _collection
        .doc(Budget.docId(categoryId, month.year, month.month))
        .set({
          'categoryId': categoryId,
          'limitCents': limitCents,
          'year': month.year,
          'month': month.month,
        }, SetOptions(merge: true));
  }

  @override
  Future<void> deleteForCategory(String categoryId, DateTime month) async {
    await _collection
        .doc(Budget.docId(categoryId, month.year, month.month))
        .delete();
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
  Future<void> setAlertFlags(
    String budgetId, {
    bool? alerted80,
    bool? alerted100,
  }) async {
    final data = <String, Object?>{
      'alerted80': ?alerted80,
      'alerted100': ?alerted100,
    };
    if (data.isEmpty) return;
    await _collection.doc(budgetId).update(data);
  }
}
