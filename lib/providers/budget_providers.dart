import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/budget_progress.dart';
import '../data/database.dart';
import '../data/repositories/budget_repository.dart';
import '../data/repositories/transaction_repository.dart';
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

/// Comprueba si un gasto cruzó los umbrales de aviso o de exceso (§7.2).
///
/// La lógica vive aquí y no en el widget: el widget solo muestra el aviso.
class BudgetAlertChecker {
  BudgetAlertChecker({
    required this.budgets,
    required this.transactions,
  });

  final BudgetRepository budgets;
  final TransactionRepository transactions;

  /// Estado del presupuesto de [categoryId] tras registrar un gasto en [month].
  Future<BudgetAlert> check({
    required int categoryId,
    required DateTime month,
  }) async {
    final budget = await budgets.getForCategory(categoryId, month);
    if (budget == null) return const BudgetAlert.none();

    final spent = await transactions.getCategorySpending(categoryId, month);
    final progress = BudgetProgress(
      spentCents: spent,
      limitCents: budget.limitCents,
    );

    if (progress.isExceeded) {
      return BudgetAlert(
        level: BudgetAlertLevel.exceeded,
        spentCents: spent,
        limitCents: budget.limitCents,
      );
    }
    if (progress.reachedWarning) {
      return BudgetAlert(
        level: BudgetAlertLevel.warning,
        spentCents: spent,
        limitCents: budget.limitCents,
      );
    }
    return const BudgetAlert.none();
  }
}

final budgetAlertCheckerProvider = Provider<BudgetAlertChecker>((ref) {
  return BudgetAlertChecker(
    budgets: ref.watch(budgetRepositoryProvider),
    transactions: ref.watch(transactionRepositoryProvider),
  );
});
