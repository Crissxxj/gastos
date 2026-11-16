import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/database.dart';
import '../data/repositories/category_repository.dart';
import 'database_provider.dart';

/// Repositorio de categorías.
final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(ref.watch(databaseProvider));
});

/// Todas las categorías, en tiempo real.
final categoriesProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchAll();
});

/// Categorías de un tipo (gasto o ingreso), en tiempo real.
final categoriesByTypeProvider =
    StreamProvider.family<List<Category>, TransactionType>((ref, type) {
      return ref.watch(categoryRepositoryProvider).watchByType(type);
    });

/// Una categoría concreta, para la pantalla de presupuesto.
final categoryByIdProvider = FutureProvider.family<Category?, int>((ref, id) {
  return ref.watch(categoryRepositoryProvider).getById(id);
});
