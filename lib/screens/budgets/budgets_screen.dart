import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../data/database.dart';
import '../../providers/budget_providers.dart';
import '../../providers/category_providers.dart';
import '../../providers/transaction_providers.dart';
import '../../widgets/budget_progress_bar.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/month_selector.dart';

/// Pantalla de Presupuestos: límite del mes y barra de progreso de cada
/// categoría de gasto (§7.5).
class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final month = ref.watch(selectedMonthProvider);
    final categoriesAsync = ref.watch(
      categoriesByTypeProvider(TransactionType.expense),
    );
    final budgetsAsync = ref.watch(budgetsForMonthProvider(month));
    final spendingAsync = ref.watch(spendingByCategoryProvider(month));

    final controller = ref.read(selectedMonthProvider.notifier);
    final budgets = {
      for (final budget in budgetsAsync.value ?? const <Budget>[])
        budget.categoryId: budget,
    };
    final spending = spendingAsync.value ?? const <int, int>{};

    return Scaffold(
      appBar: AppBar(title: const Text('Presupuestos')),
      body: categoriesAsync.when(
        data: (categories) {
          if (categories.isEmpty) {
            return const EmptyState(
              icon: Icons.savings_outlined,
              title: 'Sin categorías de gasto',
              message: 'Crea una categoría de gasto para poder ponerle un límite.',
            );
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              MonthSelector(
                month: month,
                onPrevious: controller.previous,
                onNext: controller.next,
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Toca una categoría para poner o cambiar su límite mensual.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              for (final category in categories)
                _BudgetTile(
                  category: category,
                  budget: budgets[category.id],
                  spentCents: spending[category.id] ?? 0,
                ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const EmptyState(
          icon: Icons.error_outline,
          title: 'No se pudieron cargar los presupuestos',
          message: 'Inténtalo de nuevo en un momento.',
        ),
      ),
    );
  }
}

/// Fila de una categoría con su límite y su barra de progreso.
class _BudgetTile extends StatelessWidget {
  const _BudgetTile({
    required this.category,
    required this.budget,
    required this.spentCents,
  });

  final Category category;
  final Budget? budget;
  final int spentCents;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = CategoryVisuals.colorFromValue(category.colorValue);
    final limit = budget?.limitCents;

    return ListTile(
      onTap: () => context.push('/presupuesto/${category.id}'),
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.18),
        child: Icon(
          CategoryVisuals.iconFromCode(category.iconCode),
          color: color,
        ),
      ),
      title: Text(category.name),
      subtitle: limit == null
          ? Text(
              'Sin límite',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          : BudgetProgressBar(spentCents: spentCents, limitCents: limit),
      trailing: const Icon(Icons.chevron_right),
    );
  }
}
