/// Constantes globales de la aplicación.
abstract final class AppConstants {
  /// Nombre visible de la app.
  static const String appName = 'Gastos';

  /// Locale de toda la interfaz.
  static const String locale = 'es';

  /// Símbolo de moneda inicial (§7.7: por defecto USD).
  static const String defaultCurrencySymbol = r'$';

  /// Días máximos hacia el futuro permitidos al registrar un movimiento (§7.2).
  static const int maxFutureDays = 365;

  /// Longitud máxima de la nota de un movimiento (§7.2).
  static const int maxNoteLength = 100;

  /// Longitud máxima del nombre de una categoría (§6).
  static const int maxCategoryNameLength = 40;

  /// Número de meses mostrados en el gráfico de barras (§7.4).
  static const int statsMonths = 6;

  /// Porcentaje de aviso de un presupuesto (§7.5).
  static const int budgetWarningPercent = 80;

  /// Porcentaje que se considera exceso de presupuesto (§7.5).
  static const int budgetExceededPercent = 100;

  /// Porcentaje a partir del cual la barra de progreso pasa a amarillo (§7.5).
  static const int budgetCautionPercent = 70;
}
