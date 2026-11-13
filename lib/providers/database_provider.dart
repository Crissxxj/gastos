import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';

/// Instancia única de la base de datos de la app.
final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

/// Abre la base de datos y ejecuta la migración pendiente.
///
/// En el primer arranque crea el esquema y las 12 categorías por defecto.
final databaseInitializationProvider = FutureProvider<void>((ref) async {
  await ref.watch(databaseProvider).initialize();
});
