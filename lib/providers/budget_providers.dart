import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../data/repositories/budget_repository.dart';
import 'database_provider.dart';
import 'transaction_providers.dart';

/// Repositorio de presupuestos.
final budgetRepositoryProvider = Provider<BudgetRepository>((ref) {
  return BudgetRepository(ref.watch(databaseProvider));
});

/// Presupuestos de un mes, en tiempo real.
final budgetsForMonthProvider =
    StreamProvider.family<List<Budget>, DateTime>((ref, month) {
      return ref.watch(budgetRepositoryProvider).watchMonth(month);
    });

/// Presupuesto de una categoría en el mes seleccionado.
final budgetForCategoryProvider = FutureProvider.family<Budget?, int>((
  ref,
  categoryId,
) {
  final month = ref.watch(selectedMonthProvider);
  return ref.watch(budgetRepositoryProvider).getForCategory(categoryId, month);
});
