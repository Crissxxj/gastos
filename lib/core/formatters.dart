import 'dart:async';

import 'package:intl/date_symbol_data_local.dart';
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

  static bool _dateSymbolsReady = false;

  /// Garantiza que los símbolos de fecha de `intl` estén registrados.
  ///
  /// `initializeDateFormatting` registra los datos de **todos** los locales de
  /// forma síncrona (solo devuelve un Future ya completado), así que puede
  /// llamarse en cualquier momento. `main()` también lo hace, pero dejarlo
  /// aquí evita que un test o un reinicio en caliente fallen al formatear una
  /// fecha.
  static void _ensureDateSymbols() {
    if (_dateSymbolsReady) return;
    unawaited(initializeDateFormatting(AppConstants.locale));
    _dateSymbolsReady = true;
  }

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
  static String month(DateTime date) {
    _ensureDateSymbols();
    return DateFormat('MMMM yyyy', AppConstants.locale).format(date);
  }

  /// Día completo, por ejemplo `jueves, 12 de noviembre de 2026`.
  static String day(DateTime date) {
    _ensureDateSymbols();
    return DateFormat(
      "EEEE d 'de' MMMM 'de' yyyy",
      AppConstants.locale,
    ).format(date);
  }

  /// Día corto, por ejemplo `12 nov`.
  static String shortDay(DateTime date) {
    _ensureDateSymbols();
    return DateFormat('d MMM', AppConstants.locale).format(date);
  }

  /// Mes abreviado, por ejemplo `sept`.
  static String shortMonth(DateTime date) {
    _ensureDateSymbols();
    return DateFormat('MMM', AppConstants.locale).format(date);
  }

  /// Fecha corta, por ejemplo `12/11/2026`.
  static String shortDate(DateTime date) {
    _ensureDateSymbols();
    return DateFormat('dd/MM/yyyy', AppConstants.locale).format(date);
  }

  /// Convierte centavos a un texto editable (`1234` → `12.34`).
  static String centsToInput(int cents) {
    final absolute = cents.abs();
    final units = absolute ~/ 100;
    final decimals = (absolute % 100).toString().padLeft(2, '0');
    return '$units.$decimals';
  }

  /// Convierte el texto de un monto a centavos enteros.
  ///
  /// Reglas (§7.2 + NOTAS.md §4):
  /// - se admite `.` o `,` como separador decimal;
  /// - no se admiten separadores de miles ni más de 2 decimales;
  /// - la conversión es **aritmética entera**, sin `double` intermedio;
  /// - devuelve `null` si el texto no representa un número válido.
  static int? parseCents(String input) {
    var text = input.trim().replaceAll(' ', '');
    if (text.isEmpty) return null;

    text = text.replaceAll(',', '.');
    final parts = text.split('.');
    if (parts.length > 2) return null;

    final unitsText = parts[0].isEmpty ? '0' : parts[0];
    if (!RegExp(r'^\d+$').hasMatch(unitsText)) return null;
    final units = int.tryParse(unitsText);
    if (units == null) return null;

    var cents = 0;
    if (parts.length == 2) {
      final decimalsText = parts[1];
      if (decimalsText.length > 2) return null;
      if (!RegExp(r'^\d*$').hasMatch(decimalsText)) return null;
      if (decimalsText.isNotEmpty) {
        final decimals = int.parse(decimalsText);
        cents = decimals * (decimalsText.length == 1 ? 10 : 1);
      }
    }

    return units * 100 + cents;
  }
}
