import 'package:flutter/material.dart';

import '../core/budget_progress.dart';
import '../core/constants.dart';
import '../core/formatters.dart';

/// Barra de progreso de un presupuesto.
///
/// Colores (§7.5 y NOTAS.md §4): verde por debajo del 70 %, amarillo entre
/// el 70 % y el 99 %, rojo desde el 100 %.
class BudgetProgressBar extends StatelessWidget {
  const BudgetProgressBar({
    super.key,
    required this.spentCents,
    required this.limitCents,
  });

  /// Gasto acumulado de la categoría, en centavos.
  final int spentCents;

  /// Límite mensual configurado, en centavos.
  final int limitCents;

  /// Color de la barra según el estado del presupuesto.
  static Color colorFor(BudgetProgress progress, ColorScheme scheme) {
    switch (progress.status) {
      case BudgetStatus.exceeded:
        return scheme.error;
      case BudgetStatus.caution:
      case BudgetStatus.warning:
        return const Color(0xFFF9A825);
      case BudgetStatus.ok:
        return AppConstants.incomeColor;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = BudgetProgress(
      spentCents: spentCents,
      limitCents: limitCents,
    );
    final color = colorFor(progress, theme.colorScheme);
    final ratio = (progress.percent / 100).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 8,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${Formatters.money(spentCents)} de ${Formatters.money(limitCents)} '
          '(${progress.percent.round()} %)',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
