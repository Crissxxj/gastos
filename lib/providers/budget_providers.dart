import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/cloud_async.dart';
import '../data/models.dart';
import '../data/repositories/budget_repository.dart';
import '../services/budget_alert_service.dart';
import '../services/notification_service.dart';
import 'auth_providers.dart';
import 'transaction_providers.dart';

/// Repositorio de presupuestos (Firestore: `users/{uid}/budgets`).
///
/// Se reconstruye cuando cambia la sesión; los tests lo sustituyen por un
/// repositorio en memoria.
final budgetRepositoryProvider = Provider<BudgetRepository>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) throw StateError('Sin sesión iniciada');
  return FirestoreBudgetRepository(
    db: ref.watch(firestoreProvider),
    userId: userId,
  );
});

/// Servicio de notificaciones locales (§7.5).
///
/// Se puede sustituir en los tests con `overrideWithValue`.
final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

/// Servicio de alertas de presupuesto (§7.2 y §7.5).
final budgetAlertServiceProvider = Provider<BudgetAlertService>((ref) {
  return BudgetAlertService(
    budgets: ref.watch(budgetRepositoryProvider),
    transactions: ref.watch(transactionRepositoryProvider),
    notifications: ref.watch(notificationServiceProvider),
  );
});

/// Presupuestos de un mes, en tiempo real.
final budgetsForMonthProvider =
    StreamProvider.family<List<Budget>, DateTime>((ref, month) {
      return withInitialTimeout(
        ref.watch(budgetRepositoryProvider).watchMonth(month),
      );
    });

/// Presupuesto de una categoría en el mes seleccionado.
final budgetForCategoryProvider =
    FutureProvider.family<Budget?, String>((ref, categoryId) {
  final month = ref.watch(selectedMonthProvider);
  return withTimeout(
    ref.watch(budgetRepositoryProvider).getForCategory(categoryId, month),
  );
});
