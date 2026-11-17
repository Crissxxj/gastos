import 'package:drift/drift.dart';

import '../../core/constants.dart';
import '../database.dart';

/// La categoría no existe.
class CategoryNotFoundException implements Exception {
  const CategoryNotFoundException(this.id);

  final int id;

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
class CategoryRepository {
  CategoryRepository(this._db);

  final AppDatabase _db;

  /// Todas las categorías, agrupadas por tipo y ordenadas por nombre.
  Stream<List<Category>> watchAll() => (_db.select(_db.categories)
        ..orderBy([
          (c) => OrderingTerm.asc(c.type),
          (c) => OrderingTerm.asc(c.name),
        ]))
      .watch();

  /// Todas las categorías, de una sola vez.
  Future<List<Category>> getAll() => (_db.select(_db.categories)
        ..orderBy([
          (c) => OrderingTerm.asc(c.type),
          (c) => OrderingTerm.asc(c.name),
        ]))
      .get();

  /// Categorías de un tipo concreto.
  Stream<List<Category>> watchByType(TransactionType type) =>
      (_db.select(_db.categories)
            ..where((c) => c.type.equals(type.value))
            ..orderBy([(c) => OrderingTerm.asc(c.name)]))
          .watch();

  /// Todas las categorías de un tipo, de una sola vez.
  Future<List<Category>> getByType(TransactionType type) =>
      (_db.select(_db.categories)
            ..where((c) => c.type.equals(type.value))
            ..orderBy([(c) => OrderingTerm.asc(c.name)]))
          .get();

  Future<Category?> getById(int id) => (_db.select(_db.categories)
        ..where((c) => c.id.equals(id)))
      .getSingleOrNull();

  /// Categoría protegida "Otros" de un tipo (expense o income).
  Future<Category?> findOther(TransactionType type) =>
      (_db.select(_db.categories)
            ..where(
              (c) =>
                  c.type.equals(type.value) &
                  c.name.equals(CategoryVisuals.otherName),
            ))
          .getSingleOrNull();

  /// Crea una categoría. Falla si el nombre ya existe en ese tipo.
  Future<int> create({
    required String name,
    required int iconCode,
    required int colorValue,
    required TransactionType type,
    bool isDefault = false,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw const InvalidCategoryNameException();
    await _ensureNameIsFree(trimmed, type);

    return _db.into(_db.categories).insert(
      CategoriesCompanion.insert(
        name: trimmed,
        iconCode: iconCode,
        colorValue: colorValue,
        type: type.value,
        isDefault: Value(isDefault),
      ),
    );
  }

  /// Actualiza nombre, icono y color de una categoría.
  Future<void> update({
    required int id,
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

    await (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(
        name: Value(trimmed),
        iconCode: Value(iconCode),
        colorValue: Value(colorValue),
      ),
    );
  }

  /// Elimina una categoría (§6).
  ///
  /// En una única transacción: reasigna sus movimientos al "Otros" del mismo
  /// tipo, borra sus presupuestos y finally borra la categoría.
  Future<void> delete(int id) async {
    await _db.transaction(() async {
      final category = await getById(id);
      if (category == null) throw CategoryNotFoundException(id);

      if (category.isDefault && category.name == CategoryVisuals.otherName) {
        throw const ProtectedCategoryException();
      }

      final type = TransactionType.fromValue(category.type);
      final other = await findOther(type);
      if (other != null && other.id != id) {
        await (_db.update(_db.transactions)
              ..where((t) => t.categoryId.equals(id)))
            .write(TransactionsCompanion(categoryId: Value(other.id)));
      }

      await (_db.delete(_db.budgets)..where((b) => b.categoryId.equals(id))).go();
      await (_db.delete(_db.categories)..where((c) => c.id.equals(id))).go();
    });
  }

  /// Restaura las categorías por defecto (§7.7, "borrar todos los datos").
  ///
  /// Borra las categorías creadas por el usuario (sus movimientos pasan al
  /// "Otros" del mismo tipo) y vuelve a insertar las categorías por defecto
  /// que falten.
  Future<void> restoreDefaults() async {
    final custom = await (_db.select(
      _db.categories,
    )..where((c) => c.isDefault.equals(false))).get();

    for (final category in custom) {
      await delete(category.id);
    }

    final existing = {
      for (final category in await getAll()) '${category.type}:${category.name}',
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

  /// Comprueba que no exista otra categoría con el mismo nombre en el tipo.
  Future<void> _ensureNameIsFree(
    String name,
    TransactionType type, {
    int? ignoreId,
  }) async {
    final normalized = name.toLowerCase();
    final query = _db.select(_db.categories)
      ..where(
        (c) =>
            c.type.equals(type.value) &
            c.name.lower().equals(normalized),
      );

    if (ignoreId != null) {
      query.where((c) => c.id.equals(ignoreId).not());
    }

    final existing = await query.getSingleOrNull();
    if (existing != null) throw DuplicateCategoryException(name);
  }
}
