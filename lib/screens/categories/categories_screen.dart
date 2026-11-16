import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../data/database.dart';
import '../../providers/category_providers.dart';
import '../../widgets/empty_state.dart';

/// Listado de categorías, separado por tipo, con crear, editar y eliminar
/// (§7.6).
class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: TransactionType.values.length,
    vsync: this,
  );

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// Tipo de la pestaña activa: el de las categorías nuevas.
  TransactionType get _currentType =>
      TransactionType.values[_tabController.index];

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Categorías'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Gastos'),
            Tab(text: 'Ingresos'),
          ],
        ),
      ),
      body: categoriesAsync.when(
        data: (categories) => TabBarView(
          controller: _tabController,
          children: [
            for (final type in TransactionType.values)
              _CategoryList(
                categories: categories
                    .where((category) => category.type == type.value)
                    .toList(),
              ),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const EmptyState(
          icon: Icons.error_outline,
          title: 'No se pudieron cargar las categorías',
          message: 'Inténtalo de nuevo en un momento.',
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/categoria/nuevo?tipo=${_currentType.value}'),
        icon: const Icon(Icons.add),
        label: const Text('Nueva categoría'),
      ),
    );
  }
}

/// Lista de categorías de un tipo.
class _CategoryList extends StatelessWidget {
  const _CategoryList({required this.categories});

  final List<Category> categories;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (categories.isEmpty) {
      return const EmptyState(
        icon: Icons.category_outlined,
        title: 'Todavía no hay categorías',
        message: 'Crea una con el botón "+" para usarla en tus movimientos.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: categories.length,
      itemBuilder: (context, index) {
        final category = categories[index];
        final color = CategoryVisuals.colorFromValue(category.colorValue);
        final isDefault = category.isDefault;
        final isOther =
            isDefault && category.name == CategoryVisuals.otherName;

        return ListTile(
          onTap: () => context.push('/categoria/${category.id}'),
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.18),
            child: Icon(
              CategoryVisuals.iconFromCode(category.iconCode),
              color: color,
            ),
          ),
          title: Text(category.name),
          subtitle: isDefault              ? Text(
                  'Categoría por defecto',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              : null,
          trailing: isOther
              ? Tooltip(
                  message: 'No se puede eliminar',
                  child: Icon(
                    Icons.lock_outline,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              : const Icon(Icons.chevron_right),
        );
      },
    );
  }
}
