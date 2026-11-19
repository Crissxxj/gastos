import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../providers/budget_providers.dart';
import '../../providers/category_providers.dart';
import '../../providers/transaction_providers.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/month_selector.dart';
import '../../widgets/transaction_tile.dart';

/// Historial de movimientos: lista agrupada por día, con filtros por mes,
/// tipo y categoría, búsqueda por nota, borrado deslizando y deshacer (§7.3).
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Elimina un movimiento y ofrece deshacerlo (§7.3).
  Future<void> _deleteWithUndo(Transaction transaction) async {
    final repository = ref.read(transactionRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);

    try {
      await repository.delete(transaction.id);
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('No se pudo eliminar el movimiento')),
        );
      }
      return;
    }

    // Si el movimiento era un gasto, los umbrales del presupuesto se
    // rearman si el gasto de la categoría baja del nivel (§7.5).
    if (transaction.type == TransactionType.expense.value) {
      await ref
          .read(budgetAlertServiceProvider)
          .check(
            categoryId: transaction.categoryId,
            month: transaction.date,
          );
    }

    if (!mounted) return;

    messenger.showSnackBar(
      SnackBar(
        content: const Text('Movimiento eliminado'),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () {
            repository.restore(
              amountCents: transaction.amountCents,
              type: TransactionType.fromValue(transaction.type),
              categoryId: transaction.categoryId,
              date: transaction.date,
              note: transaction.note,
            );
          },
        ),
      ),
    );
  }

  /// Selector de categoría en una hoja inferior (§7.3).
  Future<void> _pickCategory(
    List<Category> categories,
    String? selectedId,
  ) async {
    final controller = ref.read(historyFilterProvider.notifier);

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: const Text('Todas las categorías'),
                trailing: selectedId == null
                    ? const Icon(Icons.check)
                    : null,
                onTap: () {
                  controller.setCategoryId(null);
                  Navigator.of(sheetContext).pop();
                },
              ),
              const Divider(),
              for (final type in TransactionType.values) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(
                    type == TransactionType.expense ? 'Gastos' : 'Ingresos',
                    style: Theme.of(sheetContext).textTheme.labelLarge,
                  ),
                ),
                for (final category in categories.where(
                  (c) => c.type == type.value,
                ))
                  ListTile(
                    title: Text(category.name),
                    trailing: category.id == selectedId
                        ? const Icon(Icons.check)
                        : null,
                    onTap: () {
                      controller.setCategoryId(category.id);
                      Navigator.of(sheetContext).pop();
                    },
                  ),
              ],
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final month = ref.watch(selectedMonthProvider);
    final filter = ref.watch(historyFilterProvider);
    final transactionsAsync = ref.watch(filteredTransactionsProvider(filter));
    final categoriesAsync = ref.watch(categoriesProvider);

    final categories = categoriesAsync.value ?? const <Category>[];
    final selectedCategory = categories
        .where((c) => c.id == filter.categoryId)
        .firstOrNull;
    final hasFilters =
        filter.type != null ||
        filter.categoryId != null ||
        (filter.noteQuery?.isNotEmpty ?? false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial'),
        actions: [
          if (hasFilters)
            IconButton(
              tooltip: 'Limpiar filtros',
              icon: const Icon(Icons.filter_alt_off),
              onPressed: () {
                _searchController.clear();
                ref.read(historyFilterProvider.notifier).clear();
              },
            ),
        ],
      ),
      body: Column(
        children: [
          MonthSelector(
            month: month,
            onPrevious: () => ref.read(selectedMonthProvider.notifier).previous(),
            onNext: () => ref.read(selectedMonthProvider.notifier).next(),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) => ref
                        .read(historyFilterProvider.notifier)
                        .setNoteQuery(value),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Buscar en las notas',
                      prefixIcon: const Icon(Icons.search),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ActionChip(
                  avatar: const Icon(Icons.category_outlined, size: 18),
                  label: Text(
                    selectedCategory?.name ?? 'Categoría',
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: categories.isEmpty
                      ? null
                      : () => _pickCategory(categories, filter.categoryId),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Todos'),
                  selected: filter.type == null,
                  onSelected: (_) => ref
                      .read(historyFilterProvider.notifier)
                      .setType(null),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Gastos'),
                  selected: filter.type == TransactionType.expense,
                  onSelected: (_) => ref
                      .read(historyFilterProvider.notifier)
                      .setType(TransactionType.expense),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Ingresos'),
                  selected: filter.type == TransactionType.income,
                  onSelected: (_) => ref
                      .read(historyFilterProvider.notifier)
                      .setType(TransactionType.income),
                ),
              ],
            ),
          ),
          const Divider(height: 24),
          Expanded(
            child: transactionsAsync.when(
              data: (transactions) {
                if (transactions.isEmpty) {
                  return EmptyState(
                    icon: Icons.receipt_long,
                    title: hasFilters
                        ? 'Sin resultados'
                        : 'Sin movimientos este mes',
                    message: hasFilters
                        ? 'Prueba a cambiar los filtros o la búsqueda.'
                        : 'Los movimientos que registres aparecerán aquí '
                              'agrupados por día.',
                  );
                }

                final rows = _groupByDay(transactions);
                final categoriesById = {
                  for (final category in categories) category.id: category,
                };

                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: rows.length,
                  itemBuilder: (context, index) {
                    final row = rows[index];

                    if (row is DateTime) {
                      return _DayHeader(date: row);
                    }

                    final transaction = row as Transaction;
                    final category = categoriesById[transaction.categoryId];
                    if (category == null) return const SizedBox.shrink();

                    return Dismissible(
                      key: ValueKey(transaction.id),
                      direction: DismissDirection.endToStart,
                      // `resizeDuration: null` evita el estado "descartado":
                      // si la lista no se refrescara dentro de los 300 ms del
                      // animate, Flutter lanzaría "A dismissed Dismissible
                      // widget is still part of the tree". La fila desaparece
                      // cuando el stream de la base actualiza la lista.
                      resizeDuration: null,
                      background: Container(
                        color: theme.colorScheme.error,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 24),
                        child: Icon(
                          Icons.delete_outline,
                          color: theme.colorScheme.onError,
                        ),
                      ),
                      confirmDismiss: (_) async {
                        await _deleteWithUndo(transaction);
                        return true;
                      },
                      child: TransactionTile(
                        transaction: transaction,
                        category: category,
                        onTap: () => context.push('/movimiento/${transaction.id}'),
                        onDelete: () => _deleteWithUndo(transaction),
                      ),
                    );
                  },
                );
              },
              loading: () => const SkeletonList(count: 6),
              error: (_, _) => CloudErrorState(
                onRetry: () => ref.invalidate(filteredTransactionsProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Agrupa los movimientos por día, conservando el orden descendente.
  List<Object> _groupByDay(List<Transaction> transactions) {
    final rows = <Object>[];

    DateTime? currentDay;
    for (final transaction in transactions) {
      final day = DateTime(
        transaction.date.year,
        transaction.date.month,
        transaction.date.day,
      );
      if (currentDay == null || day != currentDay) {
        currentDay = day;
        rows.add(day);
      }
      rows.add(transaction);
    }

    return rows;
  }
}

/// Encabezado de un día dentro del historial.
class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Row(
        children: [
          // Flexible: si el nombre del día es muy largo (texto grande del
          // sistema) se recorta con puntos suspensivos en vez de desbordarse.
          Flexible(
            child: Text(
              Formatters.day(date),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}
