import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../data/repositories/transaction_repository.dart';

/// Gráfico de barras de ingresos frente a gastos de los últimos meses (§7.4).
class MonthlyBarChart extends StatelessWidget {
  const MonthlyBarChart({super.key, required this.totals});

  /// Totales de cada mes, del más antiguo al más reciente.
  final List<MonthlyTotals> totals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (totals.isEmpty) {
      return const SizedBox.shrink();
    }

    // Los importes del gráfico van en unidades (no en centavos).
    final maxValue = totals.fold<double>(
      0,
      (max, total) => [
        max,
        total.incomeCents / 100,
        total.expenseCents / 100,
      ].reduce((a, b) => a > b ? a : b),
    );

    return Column(
      children: [
        SizedBox(
          height: 220,
          child: BarChart(
            BarChartData(
              maxY: maxValue <= 0 ? 100 : maxValue * 1.2,
              alignment: BarChartAlignment.spaceAround,
              barGroups: [
                for (var i = 0; i < totals.length; i++)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: totals[i].incomeCents / 100,
                        color: AppConstants.incomeColor,
                        width: 10,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                      BarChartRodData(
                        toY: totals[i].expenseCents / 100,
                        color: theme.colorScheme.error,
                        width: 10,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ],
                  ),
              ],
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 40,
                    getTitlesWidget: (value, meta) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text(
                        _axisLabel(value),
                        style: theme.textTheme.bodySmall,
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index < 0 || index >= totals.length) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          Formatters.shortMonth(totals[index].month),
                          style: theme.textTheme.bodySmall,
                        ),
                      );
                    },
                  ),
                ),
              ),
              gridData: const FlGridData(show: true, drawVerticalLine: false),
              borderData: FlBorderData(show: false),
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Wrap: si la letra es grande o la pantalla angosta, la leyenda baja
        // a la línea siguiente en vez de desbordarse.
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 24,
          runSpacing: 8,
          children: [
            _LegendChip(
              color: AppConstants.incomeColor,
              label: 'Ingresos',
            ),
            _LegendChip(color: theme.colorScheme.error, label: 'Gastos'),
          ],
        ),
      ],
    );
  }

  /// Etiqueta corta del eje vertical (sin decimales ni símbolo).
  static String _axisLabel(double value) {
    if (value <= 0) return '0';
    return value.round().toString();
  }
}

/// Muestra de la leyenda del gráfico de barras.
class _LegendChip extends StatelessWidget {
  const _LegendChip({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
