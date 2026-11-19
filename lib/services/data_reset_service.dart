import '../core/cloud_async.dart';
import '../data/repositories/budget_repository.dart';
import '../data/repositories/category_repository.dart';
import '../data/repositories/transaction_repository.dart';

/// Borra todos los datos de la app (§7.7, "Borrar todos los datos").
///
/// Borra los movimientos y los presupuestos, y **restaura las categorías por
/// defecto**. Los ajustes (moneda y tema) se conservan.
class DataResetService {
  DataResetService({
    required this.transactions,
    required this.budgets,
    required this.categories,
  });

  final TransactionRepository transactions;
  final BudgetRepository budgets;
  final CategoryRepository categories;

  /// Borra movimientos, presupuestos y categorías propias.
  Future<void> reset() async {
    await withTimeout(transactions.deleteAll());
    await withTimeout(budgets.deleteAll());
    await withTimeout(categories.restoreDefaults());
  }
}
