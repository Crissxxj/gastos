import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../data/models.dart';
import '../../data/repositories/transaction_repository.dart';
import '../../providers/budget_providers.dart';
import '../../providers/category_providers.dart';
import '../../providers/transaction_providers.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/month_selector.dart';
import '../../widgets/summary_card.dart';
import '../../widgets/transaction_tile.dart';

/// Pantalla de Inicio: selector de mes, resumen del mes y últimos
/// movimientos (§7.1).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  /// Número de movimientos que se listan bajo el resumen (§7.1).
  static const int recentLimit = 5;

  /// Quita un movimiento con confirmación (Fase 10).
  Future<void> _confirmAndDelete(
    BuildContext context,
    WidgetRef ref,
    Transaction transaction,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Quitar el movimiento?'),
        content: const Text(
          'Se eliminará de tu cuenta. No podrás recuperarlo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final repository = ref.read(transactionRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);

    try {
      await repository.delete(transaction.id);
    } catch (_) {
      if (!context.mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo quitar el movimiento')),
      );
      return;
    }

    // Si era un gasto, se rearman los umbrales del presupuesto (§7.5).
    if (transaction.type == TransactionType.expense.value) {
      await ref
          .read(budgetAlertServiceProvider)
          .check(
            categoryId: transaction.categoryId,
            month: transaction.date,
          );
    }

    if (!context.mounted) return;
    messenger.showSnackBar(
      const SnackBar(content: Text('Movimiento quitado')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final month = ref.watch(selectedMonthProvider);
    final totalsAsync = ref.watch(monthTotalsProvider);
    final transactionsAsync = ref.watch(monthTransactionsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);

    final controller = ref.read(selectedMonthProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inicio'),
        actions: [
          // Categorías y Ajustes se abren desde este menú (Fase 5 y Fase 8).
          PopupMenuButton<String>(
            tooltip: 'Menú',
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'categorias') context.push('/categorias');
              if (value == 'ajustes') context.push('/ajustes');
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'categorias',
                child: Row(
                  children: [
                    Icon(Icons.category_outlined),
                    SizedBox(width: 12),
                    Text('Categorías'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'ajustes',
                child: Row(
                  children: [
                    Icon(Icons.settings_outlined),
                    SizedBox(width: 12),
                    Text('Ajustes'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        // El espacio inferior evita que el FAB tape el último movimiento.
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          MonthSelector(
            month: month,
            onPrevious: controller.previous,
            onNext: controller.next,
          ),
          const SizedBox(height: 8),
          _summary(ref, totalsAsync),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Últimos movimientos',
              style: theme.textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 4),
          ..._recentMovements(
            context,
            ref,
            transactionsAsync,
            categoriesAsync.value,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/movimiento/nuevo'),
        tooltip: 'Agregar movimiento',
        child: const Icon(Icons.add),
      ),
    );
  }

  /// Tarjeta de resumen con los totales del mes.
  Widget _summary(WidgetRef ref, AsyncValue<MonthTotals> totalsAsync) {
    return totalsAsync.when(
      data: (totals) => SummaryCard(
        key: const Key('summary-card'),
        incomeCents: totals.incomeCents,
        expenseCents: totals.expenseCents,
      ),
      loading: () => const SkeletonSummaryCard(key: Key('summary-loading')),
      error: (_, _) => _SummaryErrorCard(
        key: const Key('summary-error'),
        onRetry: () {
          ref.invalidate(monthTotalsProvider);
          ref.invalidate(monthTransactionsProvider);
        },
      ),
    );
  }

  /// Lista de los últimos movimientos del mes.
  ///
  /// Los movimientos ya llegan ordenados por fecha descendente, así que solo
  /// hay que tomar los primeros [recentLimit] (NOTAS.md §4).
  List<Widget> _recentMovements(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<Transaction>> transactionsAsync,
    List<Category>? categories,
  ) {
    return transactionsAsync.when(
      data: (transactions) {
        if (transactions.isEmpty) {
          return const [
            EmptyState(
              icon: Icons.receipt_long,
              title: 'Todavía no hay movimientos',
              message:
                  'Registra tu primer gasto o ingreso y verás aquí el resumen '
                  'de tus finanzas del mes.',
            ),
          ];
        }

        final byId = {for (final category in categories ?? []) category.id: category};
        final recent = transactions.take(recentLimit);

        return [
          for (final transaction in recent)
            if (byId[transaction.categoryId] case final category?)
              TransactionTile(
                key: ValueKey('movement-${transaction.id}'),
                transaction: transaction,
                category: category,
                onTap: () => context.push('/movimiento/${transaction.id}'),
                onDelete: () => _confirmAndDelete(context, ref, transaction),
              ),
        ];
      },
      loading: () => const [
        SkeletonListTile(),
        SkeletonListTile(),
        SkeletonListTile(),
        SkeletonListTile(),
      ],
      error: (_, _) => [
        CloudErrorState(
          title: 'No se pudieron cargar los movimientos',
          onRetry: () {
            ref.invalidate(monthTransactionsProvider);
            ref.invalidate(monthTotalsProvider);
          },
        ),
      ],
    );
  }
}

/// Tarjeta compacta de error del resumen, que también se reintenta sola.
class _SummaryErrorCard extends StatefulWidget {
  const _SummaryErrorCard({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  State<_SummaryErrorCard> createState() => _SummaryErrorCardState();
}

class _SummaryErrorCardState extends State<_SummaryErrorCard> {
  Timer? _retryTimer;

  @override
  void initState() {
    super.initState();
    _scheduleRetry();
  }

  void _scheduleRetry() {
    _retryTimer?.cancel();
    _retryTimer = Timer(const Duration(seconds: 6), () {
      if (!mounted) return;
      widget.onRetry();
      _scheduleRetry();
    });
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Icon(Icons.cloud_off, color: theme.colorScheme.outline),
            const SizedBox(width: 12),
            const Expanded(child: Text('No se pudo cargar el resumen del mes')),
            TextButton(
              onPressed: () {
                widget.onRetry();
                _scheduleRetry();
              },
              child: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}
