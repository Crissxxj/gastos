import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/stats_summary.dart';
import '../data/models.dart';

/// Gráfico circular de gastos por categoría, con leyenda y porcentajes
/// (§7.4).
class SpendingPieChart extends StatelessWidget {
  const SpendingPieChart({
    super.key,
    required this.shares,
    required this.categories,
  });

  /// Gasto por categoría, ya repartido en porcentajes.
  final List<CategoryShare> shares;

  /// Categorías por id, para el nombre y el color de cada parte.
  final Map<String, Category> categories;

  /// Color de una categoría (si ya no existe, se usa el color del tema).
  Color _colorOf(CategoryShare share, ColorScheme scheme) {
    final category = categories[share.categoryId];
    if (category != null) {
      return CategoryVisuals.colorFromValue(category.colorValue);
    }
    return scheme.primary;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        SizedBox(
          height: 220,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 50,
              sections: [
                for (final share in shares)
                  PieChartSectionData(
                    value: share.cents.toDouble(),
                    color: _colorOf(share, theme.colorScheme),
                    radius: 70,
                    title: '${share.percent}%',
                    titleStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (final share in shares) _LegendRow(share: share, category: categories[share.categoryId]),
        if (shares.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Total: ${Formatters.money(shares.fold<int>(0, (sum, s) => sum + s.cents))}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

/// Fila de la leyenda: color, nombre, importe y porcentaje.
class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.share, required this.category});

  final CategoryShare share;
  final Category? category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = category == null
        ? theme.colorScheme.primary
        : CategoryVisuals.colorFromValue(category!.colorValue);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              category?.name ?? 'Categoría',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          Text(
            Formatters.money(share.cents),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 44,
            child: Text(
              '${share.percent}%',
              textAlign: TextAlign.right,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
