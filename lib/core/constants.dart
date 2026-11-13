import 'package:flutter/material.dart';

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

  /// Color de los ingresos en la interfaz.
  static const Color incomeColor = Color(0xFF2E7D32);
}

/// Tipo de movimiento: gasto o ingreso (§6).
enum TransactionType {
  expense('expense'),
  income('income');

  const TransactionType(this.value);

  /// Valor persistido en la base de datos.
  final String value;

  /// Convierte el valor persistido en el enum correspondiente.
  static TransactionType fromValue(String value) => TransactionType.values
      .firstWhere(
        (type) => type.value == value,
        orElse: () => TransactionType.expense,
      );
}

/// Iconos y colores disponibles para las categorías (§7.6).
abstract final class CategoryVisuals {
  /// Nombre reservado de la categoría "Otros" (no se puede eliminar).
  static const String otherName = 'Otros';

  /// Conjunto fijo de iconos de Material para el selector de la Fase 5.
  ///
  /// Las 12 categorías por defecto usan iconos de este mismo conjunto.
  static const List<IconData> iconSet = [
    Icons.restaurant,
    Icons.fastfood,
    Icons.local_cafe,
    Icons.directions_bus,
    Icons.directions_car,
    Icons.local_gas_station,
    Icons.flight,
    Icons.hotel,
    Icons.school,
    Icons.menu_book,
    Icons.sports_esports,
    Icons.movie,
    Icons.music_note,
    Icons.fitness_center,
    Icons.pets,
    Icons.child_care,
    Icons.medical_services,
    Icons.local_pharmacy,
    Icons.checkroom,
    Icons.dry_cleaning,
    Icons.redeem,
    Icons.card_giftcard,
    Icons.shopping_bag,
    Icons.savings,
    Icons.credit_card,
    Icons.account_balance_wallet,
    Icons.work,
    Icons.laptop_mac,
    Icons.bolt,
    Icons.more_horiz,
  ];

  /// Paleta fija de colores para las categorías.
  static const List<Color> colorPalette = [
    Color(0xFFE53935), // rojo
    Color(0xFFEC407A), // rosa
    Color(0xFFFB8C00), // naranja
    Color(0xFFF9A825), // ámbar
    Color(0xFF43A047), // verde
    Color(0xFF00897B), // verde azulado
    Color(0xFF00ACC1), // cian
    Color(0xFF1E88E5), // azul
    Color(0xFF3949AB), // índigo
    Color(0xFF8E24AA), // morado
    Color(0xFF6D4C41), // marrón
    Color(0xFF546E7A), // gris azulado
  ];

  /// Reconstruye un `IconData` a partir del codePoint persistido.
  ///
  /// Flutter 3.47 exige que los `IconData` sean constantes (`@mustBeConst`) para
  /// no romper el *icon tree-shaking* en release, por lo que no se puede
  /// construir uno en runtime con un codePoint dinámico. La solución es
  /// resolver el codePoint contra el conjunto fijo: todos los iconos
  /// guardados provienen de [iconSet].
  static IconData iconFromCode(int codePoint) =>
      _iconsByCodePoint[codePoint] ?? Icons.more_horiz;

  static final Map<int, IconData> _iconsByCodePoint = {
    for (final icon in iconSet) icon.codePoint: icon,
  };

  /// Convierte un color al entero persistido (ARGB de 32 bits).
  static int colorToValue(Color color) => color.toARGB32();

  /// Reconstruye un color a partir del entero persistido.
  static Color colorFromValue(int value) => Color(value);
}
