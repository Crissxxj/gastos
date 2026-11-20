import 'package:flutter/material.dart';

/// Constantes globales de la aplicación.
abstract final class AppConstants {
  /// Nombre visible de la app.
  static const String appName = 'Gastos';

  /// Versión de la app (se muestra en Ajustes).
  static const String appVersion = '1.0.0';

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

  /// Política de privacidad publicada (Play Store).
  static const String privacyPolicyUrl =
      'https://crissxxj.github.io/gastos-legal/privacidad.html';

  /// Página con las instrucciones para eliminar la cuenta.
  static const String deleteAccountUrl =
      'https://crissxxj.github.io/gastos-legal/eliminar-cuenta.html';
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

  /// Categorías por defecto: 8 de gasto y 4 de ingreso, cada tipo con su
  /// categoría protegida "Otros" (§6).
  ///
  /// Los colores son los de [colorPalette]: los índices no se pueden usar en
  /// una lista `const`.
  static const List<({String name, IconData icon, Color color})>
  defaultCategories = [
    (name: 'Comida', icon: Icons.restaurant, color: Color(0xFFFB8C00)),
    (name: 'Transporte', icon: Icons.directions_bus, color: Color(0xFF1E88E5)),
    (name: 'Estudios', icon: Icons.school, color: Color(0xFF3949AB)),
    (name: 'Ocio', icon: Icons.sports_esports, color: Color(0xFF8E24AA)),
    (name: 'Servicios', icon: Icons.bolt, color: Color(0xFFF9A825)),
    (name: 'Salud', icon: Icons.medical_services, color: Color(0xFFE53935)),
    (name: 'Ropa', icon: Icons.checkroom, color: Color(0xFFEC407A)),
    (name: 'Otros', icon: Icons.more_horiz, color: Color(0xFF546E7A)),
    (name: 'Mesada', icon: Icons.account_balance_wallet, color: Color(0xFF00897B)),
    (name: 'Sueldo', icon: Icons.work, color: Color(0xFF43A047)),
    (name: 'Freelance', icon: Icons.laptop_mac, color: Color(0xFF00ACC1)),
    (name: 'Otros', icon: Icons.more_horiz, color: Color(0xFF6D4C41)),
  ];

  /// Cuántas categorías por defecto son de gasto (las primeras de la lista).
  static const int defaultExpenseCount = 8;

  /// Convierte un color al entero persistido (ARGB de 32 bits).
  static int colorToValue(Color color) => color.toARGB32();

  /// Reconstruye un color a partir del entero persistido.
  static Color colorFromValue(int value) => Color(value);
}
