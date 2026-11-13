import 'constants.dart';

/// Nivel de alerta de un presupuesto (§7.2 y §7.5).
enum BudgetAlertLevel {
  /// El gasto no alcanzó ningún umbral.
  none,

  /// El gasto alcanzó al menos el 80 % del límite.
  warning,

  /// El gasto alcanzó o superó el 100 % del límite.
  exceeded,
}

/// Resultado de comprobar un presupuesto tras registrar un gasto.
class BudgetAlert {
  const BudgetAlert({
    required this.level,
    required this.spentCents,
    required this.limitCents,
  });

  /// El gasto no alcanzó ningún umbral.
  const BudgetAlert.none()
    : level = BudgetAlertLevel.none,
      spentCents = 0,
      limitCents = 0;

  final BudgetAlertLevel level;
  final int spentCents;
  final int limitCents;

  /// Hay que avisar al usuario.
  bool get hasAlert => level != BudgetAlertLevel.none;

  /// Progreso del presupuesto que originó la alerta.
  BudgetProgress get progress =>
      BudgetProgress(spentCents: spentCents, limitCents: limitCents);
}

/// Estado de un presupuesto frente a su límite (§7.5).
enum BudgetStatus {
  /// Por debajo del 70 % del límite.
  ok,

  /// Entre el 70 % y el 99 % del límite.
  caution,

  /// Entre el 80 % y el 99 %: se dispara la alerta de aviso.
  warning,

  /// Alcanzado o superado el 100 % del límite.
  exceeded,
}

/// Progreso de un presupuesto.
///
/// Clase pura (sin base de datos) para poder testear los porcentajes por
/// separado, tal como pide §9 del documento.
class BudgetProgress {
  const BudgetProgress({required this.spentCents, required this.limitCents});

  /// Gasto acumulado de la categoría en el mes.
  final int spentCents;

  /// Límite mensual configurado.
  final int limitCents;

  /// Porcentaje gastado respecto al límite (0 si no hay límite).
  double get percent =>
      limitCents <= 0 ? 0 : (spentCents * 100) / limitCents;

  /// El gasto alcanzó al menos el 70 % del límite (barra amarilla).
  bool get isCaution =>
      limitCents > 0 &&
      spentCents * 100 >= limitCents * AppConstants.budgetCautionPercent;

  /// El gasto alcanzó al menos el 80 % del límite (notificación de aviso).
  bool get reachedWarning =>
      limitCents > 0 &&
      spentCents * 100 >= limitCents * AppConstants.budgetWarningPercent;

  /// El gasto alcanzó o superó el 100 % del límite (notificación de exceso).
  bool get isExceeded =>
      limitCents > 0 &&
      spentCents * 100 >= limitCents * AppConstants.budgetExceededPercent;

  /// Estado visual de la barra de progreso.
  BudgetStatus get status {
    if (isExceeded) return BudgetStatus.exceeded;
    if (reachedWarning) return BudgetStatus.warning;
    if (isCaution) return BudgetStatus.caution;
    return BudgetStatus.ok;
  }
}
