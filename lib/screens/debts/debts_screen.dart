import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../providers/debt_providers.dart';
import '../../widgets/empty_state.dart';

/// Pantalla de Deudas (Fase 10): quién, cuánto, para cuándo y con qué
/// prioridad. Ordenadas por prioridad y fecha de pago; las pagadas al final.
class DebtsScreen extends ConsumerWidget {
  const DebtsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final debtsAsync = ref.watch(debtsProvider);
    final today = DateTime.now();

    return Scaffold(
      appBar: AppBar(title: const Text('Deudas')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/deuda/nueva'),
        icon: const Icon(Icons.add),
        label: const Text('Nueva deuda'),
      ),
      body: debtsAsync.when(
        data: (debts) {
          if (debts.isEmpty) {
            return const EmptyState(
              icon: Icons.credit_card_off,
              title: 'Sin deudas',
              message:
                  'Registra lo que le debes a alguien y aquí verás cuánto '
                  'debes, para cuándo y qué tan urgente es.',
            );
          }

          final pending = [
            for (final debt in debts)
              if (!debt.paid) debt,
          ];
          final paid = [
            for (final debt in debts)
              if (debt.paid) debt,
          ];

          final totalPending = pending.fold<int>(
            0,
            (sum, debt) => sum + debt.totalCents,
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              if (pending.isNotEmpty)
                Text(
                  'Debes ${Formatters.money(totalPending)} en total',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                'Ordenadas por prioridad y fecha de pago.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              for (final debt in pending)
                _DebtCard(debt: debt, today: today),
              if (paid.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Pagadas',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                for (final debt in paid) _DebtCard(debt: debt, today: today),
              ],
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const EmptyState(
          icon: Icons.error_outline,
          title: 'No se pudieron cargar las deudas',
          message: 'Revisa tu conexión e inténtalo de nuevo.',
        ),
      ),
    );
  }
}

/// Tarjeta de una deuda con su estado, prioridad y días restantes.
class _DebtCard extends ConsumerWidget {
  const _DebtCard({required this.debt, required this.today});

  final Debt debt;
  final DateTime today;

  Future<void> _togglePaid(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(debtRepositoryProvider);
    final paid = !debt.paid;

    // Se pide confirmación al marcar como pagada.
    if (paid) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('¿Marcar como pagada?'),
          content: Text(
            'La deuda de ${debt.name} por ${Formatters.money(debt.totalCents)} '
            'quedará como pagada.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Pagada'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    try {
      await repository.setPaid(debt.id, paid);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo actualizar la deuda')),
        );
      }
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Eliminar la deuda?'),
        content: Text('Se eliminará "${debt.name}" de tu cuenta.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(debtRepositoryProvider).delete(debt.id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo eliminar la deuda')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final status = debt.status(today);
    final days = debt.daysRemaining(today);

    // Colores por estado.
    final (Color statusColor, String statusLabel, IconData statusIcon) =
        switch (status) {
          DebtStatus.paid => (
            theme.colorScheme.primary,
            'Pagada',
            Icons.check_circle_outline,
          ),
          DebtStatus.overdue => (
            theme.colorScheme.error,
            'Vencida',
            Icons.warning_amber_rounded,
          ),
          DebtStatus.pending => days <= 3
              ? (Colors.orange.shade700, 'Pendiente', Icons.schedule)
              : (Colors.teal.shade600, 'Pendiente', Icons.schedule),
        };

    final String timeText = switch (status) {
      DebtStatus.paid => '',
      DebtStatus.overdue => 'Venció hace ${days.abs()} día${days == -1 ? '' : 's'}',
      DebtStatus.pending => days == 0
          ? 'Vence hoy'
          : days == 1
              ? 'Vence mañana'
              : 'Faltan $days días para pagar',
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    debt.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      decoration:
                          debt.paid ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
                Text(
                  Formatters.money(debt.totalCents),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: debt.paid
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.colorScheme.error,
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Opciones',
                  onSelected: (value) {
                    if (value == 'editar') {
                      context.push('/deuda/${debt.id}');
                    }
                    if (value == 'pagada') _togglePaid(context, ref);
                    if (value == 'eliminar') _delete(context, ref);
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'editar',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined),
                          SizedBox(width: 12),
                          Text('Editar'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'pagada',
                      child: Row(
                        children: [
                          Icon(
                            debt.paid
                                ? Icons.undo
                                : Icons.check_circle_outline,
                          ),
                          const SizedBox(width: 12),
                          Text(debt.paid ? 'Marcar pendiente' : 'Marcar pagada'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'eliminar',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline),
                          SizedBox(width: 12),
                          Text('Eliminar'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // Estado: pendiente, vencida o pagada.
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 15, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        statusLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                // Prioridad.
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Prioridad ${debt.priority.label.toLowerCase()}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                // Tiempo para pagar.
                if (timeText.isNotEmpty)
                  Text(
                    timeText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: status == DebtStatus.overdue
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: status == DebtStatus.overdue ||
                              (status == DebtStatus.pending && days <= 3)
                          ? FontWeight.w600
                          : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Fecha límite: ${Formatters.shortDate(debt.dueDate)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
