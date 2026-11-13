import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../data/database.dart';

/// Fila de un movimiento en el historial (§7.3).
class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    required this.category,
    this.onTap,
  });

  final Transaction transaction;
  final Category category;
  final VoidCallback? onTap;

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
      trailing: Text(
        '${isIncome ? '+' : '-'}${Formatters.money(transaction.amountCents)}',
        style: theme.textTheme.titleMedium?.copyWith(
          color: isIncome ? AppConstants.incomeColor : theme.colorScheme.error,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
