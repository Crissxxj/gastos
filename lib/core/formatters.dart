import 'package:intl/intl.dart';

import 'constants.dart';

/// Formateo de dinero y fechas en español.
///
/// Los montos se manejan siempre como enteros en centavos: la conversión a
/// texto se hace con aritmética entera para no perder precisión (ver
/// NOTAS.md §3).
abstract final class Formatters {
  static final NumberFormat _units = NumberFormat.decimalPattern(
    AppConstants.locale,
  );

  /// Formatea un monto en centavos, por ejemplo `123456` → `$1.234,56`.
  static String money(
    int cents, {
    String symbol = AppConstants.defaultCurrencySymbol,
    bool symbolAfter = false,
  }) {
    final negative = cents < 0;
    final absolute = cents.abs();
    final units = _units.format(absolute ~/ 100);
    final decimals = (absolute % 100).toString().padLeft(2, '0');
    final amount = '$units,$decimals';

    if (symbolAfter) {
      return negative ? '-$amount $symbol' : '$amount $symbol';
    }
    return negative ? '-$symbol$amount' : '$symbol$amount';
  }

  /// Mes y año, por ejemplo `septiembre de 2026`.
  static String month(DateTime date) =>
      DateFormat('MMMM yyyy', AppConstants.locale).format(date);

  /// Día completo, por ejemplo `jueves, 12 de noviembre de 2026`.
  static String day(DateTime date) => DateFormat(
    "EEEE d 'de' MMMM 'de' yyyy",
    AppConstants.locale,
  ).format(date);

  /// Día corto, por ejemplo `12 nov`.
  static String shortDay(DateTime date) =>
      DateFormat('d MMM', AppConstants.locale).format(date);

  /// Fecha corta, por ejemplo `12/11/2026`.
  static String shortDate(DateTime date) =>
      DateFormat('dd/MM/yyyy', AppConstants.locale).format(date);
}
