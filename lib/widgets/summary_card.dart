import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/formatters.dart';

/// Tarjeta de resumen del mes: ingresos, gastos y balance (§7.1).
///
/// Es un widget **puro**: recibe los montos ya calculados en centavos y no
/// conoce la base de datos. Así se puede probar por separado, tal como pide
/// §9 del documento ("pruebas de widget ... tarjeta de resumen").
class SummaryCard extends StatelessWidget {
  const SummaryCard({
    super.key,
    required this.incomeCents,
    required this.expenseCents,
  });

  /// Ingresos del mes, en centavos.
  final int incomeCents;

  /// Gastos del mes, en centavos.
  final int expenseCents;

  /// Balance del mes (ingresos - gastos), en centavos.
  int get balanceCents => incomeCents - expenseCents;

  /// Color del balance: verde si es positivo, rojo si es negativo y neutro
  /// si es cero (NOTAS.md §4).
  Color balanceColor(ColorScheme scheme) {
    if (balanceCents > 0) return AppConstants.incomeColor;
    if (balanceCents < 0) return scheme.error;
    return scheme.onSurface;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: _SummaryItem(
                    label: 'Ingresos',
                    cents: incomeCents,
                    color: AppConstants.incomeColor,
                  ),
                ),
                Expanded(
                  child: _SummaryItem(
                    label: 'Gastos',
                    cents: expenseCents,
                    color: scheme.error,
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              children: [
                Text('Balance', style: theme.textTheme.titleMedium),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    Formatters.money(balanceCents),
                    textAlign: TextAlign.right,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: balanceColor(scheme),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Columna con la etiqueta y el monto de un apartado del resumen.
class _SummaryItem extends StatelessWidget {
  const _SummaryItem({
    required this.label,
    required this.cents,
    required this.color,
  });

  final String label;
  final int cents;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            Formatters.money(cents),
            style: theme.textTheme.titleMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
