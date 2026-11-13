import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
// `material.dart` exporta un `Table` y un `Column` (widgets) que chocan con
// los nombres homónimos de drift.
import 'package:flutter/material.dart' hide Column, Table;
import 'package:path_provider/path_provider.dart';

import '../core/constants.dart';

part 'database.g.dart';

/// Categorías de gastos e ingresos (§6).
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get name =>
      text().withLength(min: 1, max: AppConstants.maxCategoryNameLength)();

  /// CodePoint del icono de Material.
  IntColumn get iconCode => integer()();

  /// Color en formato ARGB de 32 bits (`Color.toARGB32()`).
  IntColumn get colorValue => integer()();

  /// `expense` | `income`.
  TextColumn get type => text().check(
    const CustomExpression<bool>("type IN ('expense', 'income')"),
  )();

  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();

  /// No puede haber dos categorías con el mismo nombre dentro del mismo tipo.
  @override
  List<Set<Column>> get uniqueKeys => [
    {name, type},
  ];
}

/// Movimientos de ingresos y gastos (§6).
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Monto absoluto en centavos (siempre positivo).
  IntColumn get amountCents => integer()();

  /// `expense` | `income`.
  TextColumn get type => text().check(
    const CustomExpression<bool>("type IN ('expense', 'income')"),
  )();

  IntColumn get categoryId =>
      integer().references(Categories, #id, onDelete: KeyAction.restrict)();

  /// Día del movimiento, normalizado a medianoche local.
  DateTimeColumn get date => dateTime()();

  TextColumn get note => text().nullable()();
}

/// Límites mensuales por categoría (§6).
class Budgets extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get categoryId =>
      integer().references(Categories, #id, onDelete: KeyAction.cascade)();

  /// Límite mensual en centavos.
  IntColumn get limitCents => integer()();

  IntColumn get year => integer()();

  /// Mes del presupuesto (1-12).
  IntColumn get month => integer()();

  /// Ya se notificó el aviso del 80 %.
  BoolColumn get alerted80 =>
      boolean().withDefault(const Constant(false))();

  /// Ya se notificó el exceso del 100 %.
  BoolColumn get alerted100 =>
      boolean().withDefault(const Constant(false))();

  /// Un único límite por categoría, año y mes.
  @override
  List<Set<Column>> get uniqueKeys => [
    {categoryId, year, month},
  ];
}

@DriftDatabase(tables: [Categories, Transactions, Budgets])
class AppDatabase extends _$AppDatabase {
  /// Permite injectar un executor (por ejemplo una base en memoria) en tests.
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _insertDefaultCategories();
    },
    beforeOpen: (details) async {
      // SQLite no aplica las claves foráneas salvo que se activen explícitamente.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Abre la base de datos y ejecuta la migración pendiente.
  ///
  /// En el primer arranque esto crea el archivo de la base y las 12
  /// categorías por defecto (§6, criterio de aceptación de la Fase 2).
  Future<void> initialize() async {
    await customSelect('SELECT 1').get();
  }

  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'gastos',
      native: DriftNativeOptions(
        databaseDirectory: getApplicationSupportDirectory,
      ),
    );
  }

  /// Categorías iniciales: 8 de gasto y 4 de ingreso, cada tipo con su
  /// categoría protegida "Otros" (§6).
  Future<void> _insertDefaultCategories() async {
    final entries = <({String name, IconData icon, Color color})>[
      (name: 'Comida', icon: Icons.restaurant, color: CategoryVisuals.colorPalette[2]),
      (name: 'Transporte', icon: Icons.directions_bus, color: CategoryVisuals.colorPalette[7]),
      (name: 'Estudios', icon: Icons.school, color: CategoryVisuals.colorPalette[8]),
      (name: 'Ocio', icon: Icons.sports_esports, color: CategoryVisuals.colorPalette[9]),
      (name: 'Servicios', icon: Icons.bolt, color: CategoryVisuals.colorPalette[3]),
      (name: 'Salud', icon: Icons.medical_services, color: CategoryVisuals.colorPalette[0]),
      (name: 'Ropa', icon: Icons.checkroom, color: CategoryVisuals.colorPalette[1]),
      (name: CategoryVisuals.otherName, icon: Icons.more_horiz, color: CategoryVisuals.colorPalette[10]),
      (name: 'Mesada', icon: Icons.account_balance_wallet, color: CategoryVisuals.colorPalette[5]),
      (name: 'Sueldo', icon: Icons.work, color: CategoryVisuals.colorPalette[4]),
      (name: 'Freelance', icon: Icons.laptop_mac, color: CategoryVisuals.colorPalette[6]),
      (name: CategoryVisuals.otherName, icon: Icons.more_horiz, color: CategoryVisuals.colorPalette[11]),
    ];

    await batch((batch) {
      batch.insertAll(
        categories,
        [
          for (final entry in entries.take(8))
            CategoriesCompanion.insert(
              name: entry.name,
              iconCode: entry.icon.codePoint,
              colorValue: CategoryVisuals.colorToValue(entry.color),
              type: TransactionType.expense.value,
              isDefault: const Value(true),
            ),
          for (final entry in entries.skip(8))
            CategoriesCompanion.insert(
              name: entry.name,
              iconCode: entry.icon.codePoint,
              colorValue: CategoryVisuals.colorToValue(entry.color),
              type: TransactionType.income.value,
              isDefault: const Value(true),
            ),
        ],
      );
    });
  }
}
