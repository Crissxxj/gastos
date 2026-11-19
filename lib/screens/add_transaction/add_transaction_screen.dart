import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/budget_progress.dart';
import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../providers/budget_providers.dart';
import '../../providers/category_providers.dart';
import '../../providers/transaction_providers.dart';
import '../../widgets/amount_field.dart';
import '../../widgets/category_chip.dart';
import '../../widgets/skeleton.dart';

/// Pantalla de alta y edición de movimientos (§7.2).
class AddTransactionScreen extends ConsumerStatefulWidget {
  const AddTransactionScreen({super.key, this.transactionId});

  /// Si es `null` se crea un movimiento nuevo; si no, se edita el existente.
  final String? transactionId;

  @override
  ConsumerState<AddTransactionScreen> createState() =>
      _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  TransactionType _type = TransactionType.expense;
  String? _categoryId;
  DateTime _date = DateTime.now();
  bool _saving = false;
  String? _amountError;

  bool get _isEditing => widget.transactionId != null;

  @override
  void initState() {
    super.initState();

    final id = widget.transactionId;
    if (id != null) {
      Future.microtask(() => _load(id));
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  /// Carga el movimiento que se está editando.
  Future<void> _load(String id) async {
    try {
      final transaction = await ref.read(transactionByIdProvider(id).future);
      if (!mounted || transaction == null) return;

      setState(() {
        _type = TransactionType.fromValue(transaction.type);
        _categoryId = transaction.categoryId;
        _date = transaction.date;
        _amountController.text = Formatters.centsToInput(
          transaction.amountCents,
        );
        _noteController.text = transaction.note ?? '';
      });
    } catch (_) {
      // Si la nube no contesta, se avisa y se deja el formulario vacío para
      // poder escribir el movimiento igualmente (Fase 11).
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo cargar el movimiento; revisa tu conexión'),
        ),
      );
    }
  }

  /// Cambia el tipo del movimiento y reinicia la categoría (§7.2).
  void _changeType(TransactionType type) {
    if (type == _type) return;
    setState(() {
      _type = type;
      _categoryId = null;
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final maxDate = today.add(const Duration(days: AppConstants.maxFutureDays));
    final minDate = DateTime(now.year - 10);

    var initial = _date;
    if (initial.isBefore(minDate)) initial = minDate;
    if (initial.isAfter(maxDate)) initial = maxDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDate,
      lastDate: maxDate,
      helpText: 'Seleccionar fecha',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );

    if (picked != null && mounted) {
      setState(() => _date = DateTime(picked.year, picked.month, picked.day));
    }
  }

  /// Guarda el movimiento y avisa si cruzó un umbral de presupuesto (§7.2).
  Future<void> _save(String categoryId) async {
    final cents = Formatters.parseCents(_amountController.text);
    if (cents == null || cents <= 0) {
      setState(() => _amountError = 'Ingresa un monto mayor que 0');
      return;
    }

    setState(() {
      _amountError = null;
      _saving = true;
    });

    final repository = ref.read(transactionRepositoryProvider);
    final note = _noteController.text;

    try {
      if (_isEditing) {
        await repository.update(
          id: widget.transactionId!,
          amountCents: cents,
          type: _type,
          categoryId: categoryId,
          date: _date,
          note: note,
        );
      } else {
        await repository.create(
          amountCents: cents,
          type: _type,
          categoryId: categoryId,
          date: _date,
          note: note,
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar el movimiento: $error')),
      );
      return;
    }

    if (_type == TransactionType.expense) {
      // El servicio avisa dentro de la app (§7.2) y envía la notificación del
      // sistema (§7.5) si el gasto cruza el 80 % o el 100 %.
      final alert = await ref
          .read(budgetAlertServiceProvider)
          .check(
            categoryId: categoryId,
            month: _date,
            categoryName: _categoryName(categoryId),
          );
      if (mounted && alert.hasAlert) {
        _showBudgetAlert(alert);
      }
    }

    if (mounted) Navigator.of(context).pop();
  }

  /// Nombre de la categoría, para el texto de la notificación.
  String? _categoryName(String categoryId) {
    final categories = ref.read(categoriesByTypeProvider(_type)).value;
    if (categories == null) return null;
    for (final category in categories) {
      if (category.id == categoryId) return category.name;
    }
    return null;
  }

  /// Aviso en la app al cruzar el 80 % o el 100 % del presupuesto (§7.2).
  void _showBudgetAlert(BudgetAlert alert) {
    final messenger = ScaffoldMessenger.of(context);
    final color = alert.level == BudgetAlertLevel.exceeded
        ? Theme.of(context).colorScheme.error
        : const Color(0xFFF9A825);

    final message = switch (alert.level) {
      BudgetAlertLevel.exceeded =>
        'Superaste el presupuesto: ${Formatters.money(alert.spentCents)} de '
            '${Formatters.money(alert.limitCents)}',
      BudgetAlertLevel.warning =>
        'Llevas ${alert.progress.percent.round()}% del presupuesto '
            '(${Formatters.money(alert.spentCents)} de '
            '${Formatters.money(alert.limitCents)})',
      BudgetAlertLevel.none => '',
    };

    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categoriesAsync = ref.watch(categoriesByTypeProvider(_type));

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar movimiento' : 'Agregar movimiento'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            SegmentedButton<TransactionType>(
              segments: const [
                ButtonSegment(
                  value: TransactionType.expense,
                  label: Text('Gasto'),
                  icon: Icon(Icons.trending_down),
                ),
                ButtonSegment(
                  value: TransactionType.income,
                  label: Text('Ingreso'),
                  icon: Icon(Icons.trending_up),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (selection) => _changeType(selection.first),
            ),
            const SizedBox(height: 20),
            AmountField(
              controller: _amountController,
              errorText: _amountError,
              autofocus: !_isEditing,
            ),
            const SizedBox(height: 20),
            Text('Categoría', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            categoriesAsync.when(
              data: (categories) {
                if (categories.isEmpty) {
                  return const Text('No hay categorías disponibles.');
                }

                // Si la categoría actual no pertenece al tipo, se usa la
                // primera del tipo (NOTAS.md §4).
                final selectedId = categories.any((c) => c.id == _categoryId)
                    ? _categoryId
                    : categories.first.id;

                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final category in categories)
                      CategoryChip(
                        category: category,
                        selected: category.id == selectedId,
                        onSelected: () =>
                            setState(() => _categoryId = category.id),
                      ),
                  ],
                );
              },
              loading: () => const SkeletonChips(),
              error: (_, _) => const Text('No se pudieron cargar las categorías.'),
            ),
            const SizedBox(height: 20),
            Text('Fecha', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.event),
                title: Text(Formatters.day(_date)),
                trailing: const Icon(Icons.edit_calendar_outlined),
                onTap: _pickDate,
              ),
            ),
            const SizedBox(height: 20),
            Text('Nota (opcional)', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            TextField(
              controller: _noteController,
              maxLength: AppConstants.maxNoteLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Añade un detalle (máx. 100 caracteres)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving
                  ? null
                  : () {
                      final categories = categoriesAsync.value;
                      if (categories == null || categories.isEmpty) return;
                      final selectedId =
                          categories.any((c) => c.id == _categoryId)
                          ? _categoryId
                          : categories.first.id;
                      if (selectedId == null) return;
                      _save(selectedId);
                    },
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(_isEditing ? 'Guardar cambios' : 'Guardar'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
