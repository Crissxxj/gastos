import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/cloud_async.dart';
import '../core/constants.dart';
import '../data/models.dart';
import '../data/repositories/category_repository.dart';
import 'auth_providers.dart';

/// Repositorio de categorías (Firestore: `users/{uid}/categories`).
///
/// Se reconstruye cuando cambia la sesión; los tests lo sustituyen por un
/// repositorio en memoria.
final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) throw StateError('Sin sesión iniciada');
  return FirestoreCategoryRepository(
    db: ref.watch(firestoreProvider),
    userId: userId,
  );
});

/// Todas las categorías, en tiempo real.
final categoriesProvider = StreamProvider<List<Category>>((ref) {
  return withInitialTimeout(ref.watch(categoryRepositoryProvider).watchAll());
});

/// Categorías de un tipo (gasto o ingreso), en tiempo real.
final categoriesByTypeProvider =
    StreamProvider.family<List<Category>, TransactionType>((ref, type) {
      return withInitialTimeout(
        ref.watch(categoryRepositoryProvider).watchByType(type),
      );
    });

/// Una categoría concreta, para la pantalla de presupuesto.
final categoryByIdProvider =
    FutureProvider.family<Category?, String>((ref, id) {
  return withTimeout(ref.watch(categoryRepositoryProvider).getById(id));
});
