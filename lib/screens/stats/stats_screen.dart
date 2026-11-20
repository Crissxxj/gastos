import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../core/stats_summary.dart';
import '../../data/models.dart';
import '../../providers/category_providers.dart';
import '../../providers/transaction_providers.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/month_selector.dart';
import '../../widgets/monthly_bar_chart.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/spending_pie_chart.dart';
/// Pantalla de Estadísticas: gráfico circular de gastos por categoría,
/// gráfico de barras de los últimos 6 meses y la categoría en la que más se
/// gastó (§7.4).
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(selectedMonthProvider);
    final spendingAsync = ref.watch(spendingByCategoryProvider(month));
    final monthsAsync = ref.watch(lastMonthsTotalsProvider(month));
    final categoriesAsync = ref.watch(categoriesProvider);

    final categories = {
      for (final category in categoriesAsync.value ?? const <Category>[])
        category.id: category,
    };

    final controller = ref.read(selectedMonthProvider.notifier);
    final hasError = spendingAsync.hasError || monthsAsync.hasError;

    return Scaffold(
      appBar: AppBar(title: const Text('Estadísticas')),
      body: hasError
          ? Column(
              children: [
                MonthSelector(
                  month: month,
                  onPrevious: controller.previous,
                  onNext: controller.next,
                ),
                Expanded(
                  child: CloudErrorState(
                    title: 'No se pudieron cargar las estadísticas',
                    onRetry: () {
                      ref.invalidate(spendingByCategoryProvider(month));
                      ref.invalidate(lastMonthsTotalsProvider(month));
                    },
                  ),
                ),
              ],
            )
          : ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          MonthSelector(
            month: month,
            onPrevious: controller.previous,
            onNext: controller.next,
          ),
          const SizedBox(height: 8),
          _SectionCard(
            title: 'Gastos por categoría',
            subtitle: Formatters.month(month),
            child: spendingAsync.when(
              data: (spending) {
                final shares = StatsSummary.categoryShares(spending);
                if (shares.isEmpty) {
                  return const _NoData(
                    message: 'No hay gastos registrados en este mes.',
                  );
                }
                return SpendingPieChart(shares: shares, categories: categories);
              },
              loading: () => const _Loading(),
              error: (_, _) => const _NoData(
                message: 'No se pudo calcular el gasto por categoría.',
              ),
            ),
          ),
          const SizedBox(height: 12),
          _SectionCard(
            title: 'Ingresos vs gastos',
            subtitle: 'Últimos 6 meses',
            child: monthsAsync.when(
              data: (totals) {
                if (totals.isEmpty) {
                  return const _NoData(message: 'Todavía no hay datos.');
                }
                return MonthlyBarChart(totals: totals);
              },
              loading: () => const _Loading(),
              error: (_, _) => const _NoData(
                message: 'No se pudieron cargar los totales por mes.',
              ),
            ),
          ),
          const SizedBox(height: 12),
          _TopCategoryText(
            spendingAsync: spendingAsync,
            categories: categories,
            month: month,
          ),
        ],
      ),
    );
  }
}

/// Tarjeta con título y contenido.
class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

/// Texto con la categoría en la que más se gastó (§7.4).
class _TopCategoryText extends StatelessWidget {
  const _TopCategoryText({
    required this.spendingAsync,
    required this.categories,
    required this.month,
  });

  final AsyncValue<Map<String, int>> spendingAsync;
  final Map<String, Category> categories;
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return spendingAsync.maybeWhen(
      data: (spending) {
        final top = StatsSummary.topCategory(spending);
        if (top == null) {
          return const SizedBox.shrink();
        }

        final category = categories[top.categoryId];
        final name = category?.name ?? 'una categoría';

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  Icons.trending_down,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'En ${Formatters.month(month)} gastaste más en $name: '
                    '${Formatters.money(top.cents)} '
                    '(${top.percent} % del total).',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}

/// Marcador de carga dentro de una tarjeta (esqueleto, Fase 11).
class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBox(width: 120, height: 14),
          SizedBox(height: 16),
          SkeletonBox(width: double.infinity, height: 160, radius: 12),
        ],
      ),
    );
  }
}

/// Mensaje de "sin datos" dentro de una tarjeta.
class _NoData extends StatelessWidget {
  const _NoData({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SizedBox(
      height: 160,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
