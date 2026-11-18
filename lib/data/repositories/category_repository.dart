import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants.dart';
import '../models.dart';

/// La categoría no existe.
class CategoryNotFoundException implements Exception {
  const CategoryNotFoundException(this.id);

  final String id;

  @override
  String toString() => 'No existe la categoría con id $id';
}

/// El nombre de la categoría está vacío.
class InvalidCategoryNameException implements Exception {
  const InvalidCategoryNameException();

  @override
  String toString() => 'El nombre de la categoría no puede estar vacío';
}

/// Ya existe una categoría con ese nombre en ese tipo.
class DuplicateCategoryException implements Exception {
  const DuplicateCategoryException(this.name);

  final String name;

  @override
  String toString() => 'Ya existe una categoría llamada "$name"';
}

/// La categoría "Otros" está protegida y no se puede eliminar (§6).
class ProtectedCategoryException implements Exception {
  const ProtectedCategoryException();

  @override
  String toString() => 'La categoría "Otros" no se puede eliminar';
}

/// Acceso a las categorías (§6).
///
/// La interfaz permite sustituir la implementación por un doble de prueba
/// (los datos reales viven en Firestore: `users/{uid}/categories`).
abstract class CategoryRepository {
  /// Todas las categorías, agrupadas por tipo y ordenadas por nombre.
  Stream<List<Category>> watchAll();

  /// Todas las categorías, de una sola vez.
  Future<List<Category>> getAll();

  /// Categorías de un tipo concreto.
  Stream<List<Category>> watchByType(TransactionType type);

  /// Todas las categorías de un tipo, de una sola vez.
  Future<List<Category>> getByType(TransactionType type);

  Future<Category?> getById(String id);

  /// Categoría protegida "Otros" de un tipo (expense o income).
  Future<Category?> findOther(TransactionType type);

  /// Crea una categoría. Falla si el nombre ya existe en ese tipo.
  Future<String> create({
    required String name,
    required int iconCode,
    required int colorValue,
    required TransactionType type,
    bool isDefault = false,
  });

  /// Actualiza nombre, icono y color de una categoría.
  Future<void> update({
    required String id,
    required String name,
    required int iconCode,
    required int colorValue,
  });

  /// Elimina una categoría (§6).
  ///
  /// Reasigna sus movimientos al "Otros" del mismo tipo, borra sus
  /// presupuestos y finally borra la categoría.
  Future<void> delete(String id);

  /// Restaura las categorías por defecto (§7.7, "borrar todos los datos").
  ///
  /// Borra las categorías creadas por el usuario (sus movimientos pasan al
  /// "Otros" del mismo tipo) y vuelve a insertar las categorías por defecto
  /// que falten.
  Future<void> restoreDefaults();

  /// Siembra las categorías por defecto si el usuario no tiene ninguna
  /// (primera sesión de la cuenta, Fase 9).
  Future<void> ensureDefaults();
}

/// Implementación sobre Firestore (Fase 9).
class FirestoreCategoryRepository implements CategoryRepository {
  FirestoreCategoryRepository({required this.db, required this.userId});

  final FirebaseFirestore db;
  final String userId;

  CollectionReference<Map<String, Object?>> get _collection =>
      db.collection('users').doc(userId).collection('categories');

  @override
  Stream<List<Category>> watchAll() => _collection.snapshots().map(
        (snapshot) => _sorted([
          for (final doc in snapshot.docs) Category.fromMap(doc.id, doc.data()),
        ]),
      );

  @override
  Future<List<Category>> getAll() async {
    final snapshot = await _collection.get();
    return _sorted([
      for (final doc in snapshot.docs) Category.fromMap(doc.id, doc.data()),
    ]);
  }

  @override
  Stream<List<Category>> watchByType(TransactionType type) =>
      _collection.where('type', isEqualTo: type.value).snapshots().map(
            (snapshot) => _sortedByName([
              for (final doc in snapshot.docs)
                Category.fromMap(doc.id, doc.data()),
            ]),
          );

  @override
  Future<List<Category>> getByType(TransactionType type) async {
    final snapshot = await _collection
        .where('type', isEqualTo: type.value)
        .get();
    return _sortedByName([
      for (final doc in snapshot.docs) Category.fromMap(doc.id, doc.data()),
    ]);
  }

  @override
  Future<Category?> getById(String id) async {
    final doc = await _collection.doc(id).get();
    if (!doc.exists) return null;
    return Category.fromMap(doc.id, doc.data()!);
  }

  @override
  Future<Category?> findOther(TransactionType type) async {
    final snapshot = await _collection
        .where('type', isEqualTo: type.value)
        .where('name', isEqualTo: CategoryVisuals.otherName)
        .limit(1)
        .get();
    if (snapshot.docs.isEmpty) return null;
    return Category.fromMap(snapshot.docs.first.id, snapshot.docs.first.data());
  }

  @override
  Future<String> create({
    required String name,
    required int iconCode,
    required int colorValue,
    required TransactionType type,
    bool isDefault = false,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw const InvalidCategoryNameException();
    await _ensureNameIsFree(trimmed, type);

    final doc = await _collection.add({
      'name': trimmed,
      'iconCode': iconCode,
      'colorValue': colorValue,
      'type': type.value,
      'isDefault': isDefault,
    });
    return doc.id;
  }

  @override
  Future<void> update({
    required String id,
    required String name,
    required int iconCode,
    required int colorValue,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw const InvalidCategoryNameException();

    final category = await getById(id);
    if (category == null) throw CategoryNotFoundException(id);

    final type = TransactionType.fromValue(category.type);
    await _ensureNameIsFree(trimmed, type, ignoreId: id);

    await _collection.doc(id).update({
      'name': trimmed,
      'iconCode': iconCode,
      'colorValue': colorValue,
    });
  }

  @override
  Future<void> delete(String id) async {
    final category = await getById(id);
    if (category == null) throw CategoryNotFoundException(id);

    if (category.isDefault && category.name == CategoryVisuals.otherName) {
      throw const ProtectedCategoryException();
    }

    final type = TransactionType.fromValue(category.type);
    final other = await findOther(type);

    final batch = db.batch();

    // Los movimientos de la categoría pasan al "Otros" del mismo tipo.
    if (other != null && other.id != id) {
      final movements = await db
          .collection('users')
          .doc(userId)
          .collection('transactions')
          .where('categoryId', isEqualTo: id)
          .get();
      for (final doc in movements.docs) {
        batch.update(doc.reference, {'categoryId': other.id});
      }
    }

    // Sus presupuestos se borran (ids deterministas, §6).
    final budgets = await db
        .collection('users')
        .doc(userId)
        .collection('budgets')
        .where('categoryId', isEqualTo: id)
        .get();
    for (final doc in budgets.docs) {
      batch.delete(doc.reference);
    }

    batch.delete(_collection.doc(id));
    await batch.commit();
  }

  @override
  Future<void> restoreDefaults() async {
    final all = await getAll();

    // Borra las categorías creadas por el usuario: sus movimientos pasan al
    // "Otros" del mismo tipo.
    for (final category in all) {
      if (!category.isDefault) {
        await delete(category.id);
      }
    }

    // Reinserta las que falten (tras el borrado, las "Otros" siempre están).
    final remaining = await getAll();
    final existing = {
      for (final category in remaining) '${category.type}:${category.name}',
    };

    final defaults = CategoryVisuals.defaultCategories;
    for (var i = 0; i < defaults.length; i++) {
      final entry = defaults[i];
      final type = i < CategoryVisuals.defaultExpenseCount
          ? TransactionType.expense
          : TransactionType.income;

      if (existing.contains('${type.value}:${entry.name}')) continue;

      await create(
        name: entry.name,
        iconCode: entry.icon.codePoint,
        colorValue: CategoryVisuals.colorToValue(entry.color),
        type: type,
        isDefault: true,
      );
    }
  }

  /// Siembra las 12 categorías por defecto si el usuario no tiene ninguna
  /// (primera sesión, Fase 9).
  @override
  Future<void> ensureDefaults() async {
    final snapshot = await _collection.limit(1).get();
    if (snapshot.docs.isNotEmpty) return;
    await restoreDefaults();
  }

  /// Comprueba que no exista otra categoría con el mismo nombre en el tipo.
  Future<void> _ensureNameIsFree(
    String name,
    TransactionType type, {
    String? ignoreId,
  }) async {
    final normalized = name.toLowerCase();
    final snapshot = await _collection
        .where('type', isEqualTo: type.value)
        .where('name', isEqualTo: name)
        .get();
    final existing = snapshot.docs.any(
      (doc) =>
          doc.id != ignoreId &&
          (doc.data()['name'] as String? ?? '').toLowerCase() == normalized,
    );
    if (existing) throw DuplicateCategoryException(name);
  }

  static List<Category> _sortedByName(List<Category> categories) {
    categories.sort((a, b) => a.name.toLowerCase().compareTo(
          b.name.toLowerCase(),
        ));
    return categories;
  }

  static List<Category> _sorted(List<Category> categories) {
    categories.sort((a, b) {
      final byType = a.type.compareTo(b.type);
      return byType != 0
          ? byType
          : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return categories;
  }
}
