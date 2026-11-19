import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/cloud_async.dart';
import '../data/models.dart';
import '../data/repositories/debt_repository.dart';
import 'auth_providers.dart';

/// Repositorio de deudas (Firestore: `users/{uid}/debts`).
///
/// Se reconstruye cuando cambia la sesión; los tests lo sustituyen por un
/// repositorio en memoria.
final debtRepositoryProvider = Provider<DebtRepository>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) throw StateError('Sin sesión iniciada');
  return FirestoreDebtRepository(
    db: ref.watch(firestoreProvider),
    userId: userId,
  );
});

/// Todas las deudas del usuario, en tiempo real.
final debtsProvider = StreamProvider<List<Debt>>((ref) {
  return withInitialTimeout(ref.watch(debtRepositoryProvider).watchAll());
});

/// Una deuda concreta, para la pantalla de edición.
final debtByIdProvider = FutureProvider.family<Debt?, String>((ref, id) {
  return withTimeout(ref.watch(debtRepositoryProvider).getById(id));
});
