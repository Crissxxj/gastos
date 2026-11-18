import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../data/models.dart';

/// Fila de un movimiento en el historial (§7.3).
class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    required this.category,
    this.onTap,
    this.onDelete,
  });

  final Transaction transaction;
  final Category category;
  final VoidCallback? onTap;

  /// Pide borrar el movimiento (botón de quitar, Fase 10).
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isIncome = transaction.type == TransactionType.income.value;
    final color = CategoryVisuals.colorFromValue(category.colorValue);
    final note = transaction.note?.trim();
    final title = (note == null || note.isEmpty) ? category.name : note;

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.16),
        child: Icon(
          CategoryVisuals.iconFromCode(category.iconCode),
          color: color,
        ),
      ),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(category.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      // Botón de quitar: borra el gasto o ingreso con una confirmación
      // (Fase 10).
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${isIncome ? '+' : '-'}${Formatters.money(transaction.amountCents)}',
            style: theme.textTheme.titleMedium?.copyWith(
              color: isIncome ? AppConstants.incomeColor : theme.colorScheme.error,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Quitar',
              icon: const Icon(Icons.close),
              color: theme.colorScheme.onSurfaceVariant,
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}
