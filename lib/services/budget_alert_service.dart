import '../core/budget_progress.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../data/repositories/budget_repository.dart';
import '../data/repositories/transaction_repository.dart';
import 'notification_service.dart';

/// Lógica de las alertas de presupuesto (§7.2 y §7.5).
///
/// Es la **única** fuente de verdad: la alerta dentro de la app (SnackBar) y
/// la notificación del sistema salen de aquí (ver NOTAS.md §4).
class BudgetAlertService {
  BudgetAlertService({
    required this.budgets,
    required this.transactions,
    required this.notifications,
  });

  final BudgetRepository budgets;
  final TransactionRepository transactions;
  final NotificationService notifications;

  /// Comprueba el presupuesto de una categoría tras un cambio en sus gastos.
  ///
  /// Envía la notificación del 80 % o del 100 % cuando el umbral se acaba de
  /// cruzar, y **vuelve a armar** los umbrales cuando el gasto baja por
  /// debajo (por ejemplo, al borrar el movimiento que los disparó).
  ///
  /// Devuelve la alerta para mostrarla dentro de la app.
  Future<BudgetAlert> check({
    required String categoryId,
    required DateTime month,
    String? categoryName,
  }) async {
    final budget = await budgets.getForCategory(categoryId, month);
    if (budget == null) return const BudgetAlert.none();

    final spent = await transactions.getCategorySpending(categoryId, month);
    final progress = BudgetProgress(
      spentCents: spent,
      limitCents: budget.limitCents,
    );
    final name = categoryName ?? 'la categoría';

    var alerted80 = budget.alerted80;
    var alerted100 = budget.alerted100;

    // Se rearman los umbrales que el gasto ya no alcanza.
    if (!progress.reachedWarning && alerted80) alerted80 = false;
    if (!progress.isExceeded && alerted100) alerted100 = false;

    // Aviso del 80 %.
    if (progress.reachedWarning && !budget.alerted80) {
      await notifications.showBudgetAlert(
        id: budget.notificationId * 2,
        title: 'Aviso de presupuesto',
        body:
            'Llevas el ${AppConstants.budgetWarningPercent} % del presupuesto '
            'de $name: ${Formatters.money(spent)} de '
            '${Formatters.money(budget.limitCents)}.',
      );
      alerted80 = true;
    }

    // Aviso del 100 %.
    if (progress.isExceeded && !budget.alerted100) {
      await notifications.showBudgetAlert(
        id: budget.notificationId * 2 + 1,
        title: 'Presupuesto superado',
        body:
            'Superaste el presupuesto de $name: '
            '${Formatters.money(spent)} de '
            '${Formatters.money(budget.limitCents)}.',
      );
      alerted100 = true;
    }

    if (alerted80 != budget.alerted80 || alerted100 != budget.alerted100) {
      await budgets.setAlertFlags(
        budget.id,
        alerted80: alerted80,
        alerted100: alerted100,
      );
    }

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
