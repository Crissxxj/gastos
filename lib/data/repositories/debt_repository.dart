import 'package:cloud_firestore/cloud_firestore.dart' as fs;

import '../../core/constants.dart';
import '../models.dart';

/// El monto de la deuda debe ser mayor que cero.
class InvalidDebtAmountException implements Exception {
  const InvalidDebtAmountException();

  @override
  String toString() => 'El monto de la deuda debe ser mayor que cero';
}

/// El nombre de la deuda está vacío.
class InvalidDebtNameException implements Exception {
  const InvalidDebtNameException();

  @override
  String toString() => 'El nombre de la deuda no puede estar vacío';
}

/// Acceso a las deudas (Fase 10).
///
/// La interfaz permite sustituir la implementación por un doble de prueba
/// (los datos reales viven en Firestore: `users/{uid}/debts`).
abstract class DebtRepository {
  /// Todas las deudas, ordenadas por prioridad y fecha de pago.
  ///
  /// Primero las no pagadas (alta → baja prioridad, y dentro de la misma
  /// prioridad las que vencen antes) y al final las pagadas.
  Stream<List<Debt>> watchAll();

  /// Una deuda concreta, o `null` si no existe.
  Future<Debt?> getById(String id);

  /// Crea una deuda y devuelve su id.
  Future<String> create({
    required String name,
    required int totalCents,
    required DateTime dueDate,
    required DebtPriority priority,
    String? note,
  });

  /// Actualiza todos los datos de una deuda.
  Future<void> update({
    required String id,
    required String name,
    required int totalCents,
    required DateTime dueDate,
    required DebtPriority priority,
    required bool paid,
    String? note,
  });

  /// Marca (o desmarca) una deuda como pagada.
  Future<void> setPaid(String id, bool paid);

  /// Elimina una deuda.
  Future<void> delete(String id);

  /// Normaliza una fecha a la medianoche local del día.
  static DateTime normalizeDate(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}

/// Implementación sobre Firestore (Fase 10).
class FirestoreDebtRepository implements DebtRepository {
  FirestoreDebtRepository({required this.db, required this.userId});

  final fs.FirebaseFirestore db;
  final String userId;

  fs.CollectionReference<Map<String, Object?>> get _collection =>
      db.collection('users').doc(userId).collection('debts');

  @override
  Stream<List<Debt>> watchAll() => _collection.snapshots().map(
        (snapshot) => _sorted([
          for (final doc in snapshot.docs) Debt.fromMap(doc.id, doc.data()),
        ]),
      );

  @override
  Future<Debt?> getById(String id) async {
    final doc = await _collection.doc(id).get();
    if (!doc.exists) return null;
    return Debt.fromMap(doc.id, doc.data()!);
  }

  @override
  Future<String> create({
    required String name,
    required int totalCents,
    required DateTime dueDate,
    required DebtPriority priority,
    String? note,
  }) async {
    _validate(name, totalCents);

    final doc = await _collection.add({
      'name': name.trim(),
      'totalCents': totalCents,
      'dueDate': DebtRepository.normalizeDate(dueDate).millisecondsSinceEpoch,
      'priority': priority.value,
      'paid': false,
      'note': _cleanNote(note),
    });
    return doc.id;
  }

  @override
  Future<void> update({
    required String id,
    required String name,
    required int totalCents,
    required DateTime dueDate,
    required DebtPriority priority,
    required bool paid,
    String? note,
  }) async {
    _validate(name, totalCents);

    await _collection.doc(id).update({
      'name': name.trim(),
      'totalCents': totalCents,
      'dueDate': DebtRepository.normalizeDate(dueDate).millisecondsSinceEpoch,
      'priority': priority.value,
      'paid': paid,
      'note': _cleanNote(note),
    });
  }

  @override
  Future<void> setPaid(String id, bool paid) =>
      _collection.doc(id).update({'paid': paid});

  @override
  Future<void> delete(String id) => _collection.doc(id).delete();

  static void _validate(String name, int totalCents) {
    if (name.trim().isEmpty) throw const InvalidDebtNameException();
    if (totalCents <= 0) throw const InvalidDebtAmountException();
  }

  static String? _cleanNote(String? note) {
    final trimmed = note?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed.length > AppConstants.maxNoteLength
        ? trimmed.substring(0, AppConstants.maxNoteLength)
        : trimmed;
  }

  /// Orden: no pagadas primero (alta → baja prioridad; a igual prioridad,
  /// vence antes la más cercana) y las pagadas al final, por fecha.
  static List<Debt> _sorted(List<Debt> debts) {
    debts.sort((a, b) {
      if (a.paid != b.paid) return a.paid ? 1 : -1;
      final byPriority = b.priority.value.compareTo(a.priority.value);
      if (byPriority != 0) return byPriority;
      return a.dueDate.compareTo(b.dueDate);
    });
    return debts;
  }
}
