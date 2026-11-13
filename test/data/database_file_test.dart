import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/data/database.dart';
import 'package:gastos/data/repositories/category_repository.dart';

/// Comprueba la ruta de base de datos **en archivo**, que es la que se usa en
/// el dispositivo (`driftDatabase` → `gastos.sqlite`).
///
/// Los tests de repositorios usan base en memoria; este test cubre el otro
/// extremo: crear el archivo, ejecutar la migración y dejar las 12 categorías
/// por defecto dentro.
void main() {
  late Directory tempDir;
  late AppDatabase db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('gastos_test');
    db = AppDatabase(NativeDatabase(File('${tempDir.path}/gastos.sqlite')));
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('crea el archivo de base de datos con las 12 categorías por defecto', () async {
    final categories = CategoryRepository(db);

    final all = await categories.getAll();

    expect(all.length, 12);
    expect(
      all.where((c) => c.type == TransactionType.expense.value).length,
      8,
    );
    expect(
      all.where((c) => c.type == TransactionType.income.value).length,
      4,
    );
    expect(
      all.every((c) => c.isDefault),
      isTrue,
    );

    // El archivo existe en disco con el esquema aplicado.
    final file = File('${tempDir.path}/gastos.sqlite');
    expect(file.existsSync(), isTrue);
    expect(file.lengthSync(), greaterThan(0));
  });

  test('reabrir la base conserva los datos y no vuelve a crear las categorías', () async {
    final categories = CategoryRepository(db);
    await categories.getAll();
    await db.close();

    db = AppDatabase(NativeDatabase(File('${tempDir.path}/gastos.sqlite')));
    final reopened = CategoryRepository(db);

    expect((await reopened.getAll()).length, 12);
  });
}
