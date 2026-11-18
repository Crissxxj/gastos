/// Parte del gasto de una categoría sobre el total del mes.
class CategoryShare {
  const CategoryShare({
    required this.categoryId,
    required this.cents,
    required this.percent,
  });

  /// Id de la categoría.
  final String categoryId;

  /// Gasto de la categoría, en centavos.
  final int cents;

  /// Porcentaje sobre el total del mes (entero, de 0 a 100).
  final int percent;

  CategoryShare copyWith({int? percent}) => CategoryShare(
    categoryId: categoryId,
    cents: cents,
    percent: percent ?? this.percent,
  );

  @override
  bool operator ==(Object other) =>
      other is CategoryShare &&
      other.categoryId == categoryId &&
      other.cents == cents &&
      other.percent == percent;

  @override
  int get hashCode => Object.hash(categoryId, cents, percent);

  @override
  String toString() =>
      'CategoryShare(categoryId: $categoryId, cents: $cents, percent: $percent)';
}

/// Cálculos de las estadísticas (§7.4).
///
/// Son **funciones puras**: no conocen la base de datos, así que los
/// porcentajes se pueden probar por separado (ver §9 del documento).
abstract final class StatsSummary {
  /// Reparte el gasto por categoría en porcentajes que suman exactamente 100.
  ///
  /// Las categorías se devuelven ordenadas de mayor a menor gasto. El
  /// redondeo se corrige de una unidad para que la suma sea 100 y así el
  /// gráfico circular y la leyenda cuadran con los datos.
  static List<CategoryShare> categoryShares(Map<String, int> spending) {
    final entries = spending.entries
        .where((entry) => entry.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final total = entries.fold<int>(0, (sum, entry) => sum + entry.value);
    if (total == 0 || entries.isEmpty) return const [];

    final percents = <int>[
      for (final entry in entries) (entry.value * 100 / total).round(),
    ];

    // El redondeo puede dejar la suma en 99 o en 101: se corrige de una en
    // una, empezando por la categoría más grande.
    var difference = 100 - percents.fold<int>(0, (sum, value) => sum + value);
    var index = 0;
    while (difference != 0) {
      final step = difference > 0 ? 1 : -1;
      percents[index] += step;
      difference -= step;
      index = (index + 1) % percents.length;
    }

    return [
      for (var i = 0; i < entries.length; i++)
        CategoryShare(
          categoryId: entries[i].key,
          cents: entries[i].value,
          percent: percents[i],
        ),
    ];
  }

  /// La categoría en la que más se gastó, o `null` si no hay gastos.
  static CategoryShare? topCategory(Map<String, int> spending) {
    final shares = categoryShares(spending);
    return shares.isEmpty ? null : shares.first;
  }
}
