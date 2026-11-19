import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../providers/budget_providers.dart';
import '../../providers/category_providers.dart';
import '../../providers/transaction_providers.dart';
import '../../widgets/amount_field.dart';
import '../../widgets/budget_progress_bar.dart';
import '../../widgets/skeleton.dart';

/// Pantalla para poner, cambiar o quitar el límite mensual de una categoría
/// (§7.5).
class BudgetFormScreen extends ConsumerStatefulWidget {
  const BudgetFormScreen({super.key, required this.categoryId});

  /// Categoría a la que pertenece el presupuesto.
  final String categoryId;

  @override
  ConsumerState<BudgetFormScreen> createState() => _BudgetFormScreenState();
}

class _BudgetFormScreenState extends ConsumerState<BudgetFormScreen> {
  final _limitController = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _hasLimit = false;
  String? _error;

  @override
  void initState() {
    super.initState();

    Future.microtask(_load);
  }

  @override
  void dispose() {
    _limitController.dispose();
    super.dispose();
  }

  /// Carga el límite actual de la categoría.
  Future<void> _load() async {
    try {
      final budget = await ref.read(
        budgetForCategoryProvider(widget.categoryId).future,
      );
      if (!mounted) return;

      setState(() {
        _loading = false;
        _hasLimit = budget != null;
        if (budget != null) {
          _limitController.text = Formatters.centsToInput(budget.limitCents);
        }
      });
    } catch (_) {
      // Si la nube no contesta, se muestra el formulario igualmente para
      // poder escribir el límite (Fase 11: nunca dejar la ruedita).
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'No se pudo cargar el límite actual';
      });
    }
  }

  /// Guarda el límite y pide el permiso de notificaciones la primera vez
  /// (§7.5: el permiso se pide tras una interacción del usuario).
  Future<void> _save() async {
    final cents = Formatters.parseCents(_limitController.text);
    if (cents == null || cents <= 0) {
      setState(() => _error = 'Escribe un límite mayor que 0');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final month = ref.read(selectedMonthProvider);

    try {
      await ref
          .read(budgetRepositoryProvider)
          .upsert(
            categoryId: widget.categoryId,
            month: month,
            limitCents: cents,
          );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar el presupuesto: $error')),
      );
      return;
    }

    // Se pide el permiso de notificaciones (solo la primera vez).
    await ref.read(notificationServiceProvider).requestPermission();

    if (mounted) Navigator.of(context).pop();
  }

  /// Quita el límite de la categoría.
  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Quitar el límite?'),
        content: const Text(
          'La categoría volverá a no tener presupuesto y dejarás de recibir '
          'avisos sobre ella.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final month = ref.read(selectedMonthProvider);
    await ref
        .read(budgetRepositoryProvider)
        .deleteForCategory(widget.categoryId, month);

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categoryAsync = ref.watch(categoryByIdProvider(widget.categoryId));
    final budgetAsync = ref.watch(budgetForCategoryProvider(widget.categoryId));
    final spendingAsync = ref.watch(categorySpendingProvider(widget.categoryId));

    final category = categoryAsync.value;
    final budget = budgetAsync.value;
    final spent = spendingAsync.value ?? 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Presupuesto')),
      body: _loading
          ? const SkeletonList(count: 5)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                if (category != null)
                  Center(
                    child: CircleAvatar(
                      radius: 36,
                      backgroundColor: CategoryVisuals.colorFromValue(
                        category.colorValue,
                      ).withValues(alpha: 0.18),
                      child: Icon(
                        CategoryVisuals.iconFromCode(category.iconCode),
                        size: 32,
                        color: CategoryVisuals.colorFromValue(
                          category.colorValue,
                        ),
                      ),
                    ),
                  ),
                if (category != null) ...[
                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      category.name,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    'Límite para ${Formatters.month(ref.watch(selectedMonthProvider))}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                if (budget != null) ...[
                  BudgetProgressBar(
                    spentCents: spent,
                    limitCents: budget.limitCents,
                  ),
                  const SizedBox(height: 20),
                ],
                AmountField(
                  controller: _limitController,
                  errorText: _error,
                  autofocus: budget == null,
                ),
                const SizedBox(height: 8),
                Text(
                  'Recibirás una notificación cuando llegues al 80 % y otra '
                  'cuando superes el 100 %.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check),
                  label: const Text('Guardar'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
                if (_hasLimit) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Quitar límite'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
