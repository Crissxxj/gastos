import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../providers/debt_providers.dart';
import '../../widgets/amount_field.dart';

/// Pantalla de alta y edición de deudas (Fase 10).
class DebtFormScreen extends ConsumerStatefulWidget {
  const DebtFormScreen({super.key, this.debtId});

  /// Si es `null` se crea una deuda; si no, se edita la existente.
  final String? debtId;

  @override
  ConsumerState<DebtFormScreen> createState() => _DebtFormScreenState();
}

class _DebtFormScreenState extends ConsumerState<DebtFormScreen> {
  final _nameController = TextEditingController();
  final _noteController = TextEditingController();
  final _amountController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));
  DebtPriority _priority = DebtPriority.medium;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();

    final id = widget.debtId;
    if (id != null) {
      Future.microtask(() => _load(id));
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _noteController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  /// Carga la deuda que se está editando.
  Future<void> _load(String id) async {
    try {
      final debt = await ref.read(debtByIdProvider(id).future);
      if (!mounted || debt == null) return;

      setState(() {
        _nameController.text = debt.name;
        _noteController.text = debt.note ?? '';
        _amountController.text = Formatters.centsToInput(debt.totalCents);
        _dueDate = debt.dueDate;
        _priority = debt.priority;
      });
    } catch (_) {
      // Si la nube no contesta, se avisa en vez de dejar la pantalla a medias
      // (Fase 11).
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo cargar la deuda; revisa tu conexión'),
        ),
      );
    }
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate.isBefore(today) ? today : _dueDate,
      firstDate: DateTime(today.year - 5),
      lastDate: DateTime(today.year + 10),
      helpText: 'Fecha límite de pago',
    );
    if (picked != null) {
      setState(() => _dueDate = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final cents = Formatters.parseCents(_amountController.text);
    if (cents == null || cents <= 0) {
      setState(() => _error = 'Escribe un monto mayor que 0');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final repository = ref.read(debtRepositoryProvider);
    final name = _nameController.text.trim();
    final note = _noteController.text.trim();

    try {
      final id = widget.debtId;
      if (id == null) {
        await repository.create(
          name: name,
          totalCents: cents,
          dueDate: _dueDate,
          priority: _priority,
          note: note,
        );
      } else {
        final current = await repository.getById(id);
        await repository.update(
          id: id,
          name: name,
          totalCents: cents,
          dueDate: _dueDate,
          priority: _priority,
          paid: current?.paid ?? false,
          note: note,
        );
      }

      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'No se pudo guardar la deuda: $error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateFormat = DateFormat('dd/MM/yyyy', 'es');

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.debtId == null ? 'Nueva deuda' : 'Editar deuda',
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    labelText: '¿A quién le debes?',
                    hintText: 'Por ejemplo: María, la tienda, el banco…',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Escribe a quién le debes';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                AmountField(
                  controller: _amountController,
                  autofocus: widget.debtId == null,
                ),
                const SizedBox(height: 16),

                // Fecha límite de pago.
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event_outlined),
                  title: const Text('Fecha límite de pago'),
                  subtitle: Text(dateFormat.format(_dueDate)),
                  trailing: const Icon(Icons.edit_outlined, size: 20),
                  onTap: _pickDate,
                ),
                const Divider(),

                // Prioridad.
                Text(
                  'Prioridad',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  segments: [
                    for (final priority in DebtPriority.values)
                      ButtonSegment(
                        value: priority.value,
                        label: Text(priority.label),
                        icon: Icon(
                          switch (priority) {
                            DebtPriority.low => Icons.arrow_downward,
                            DebtPriority.medium => Icons.remove,
                            DebtPriority.high => Icons.priority_high,
                          },
                          size: 18,
                        ),
                      ),
                  ],
                  selected: {_priority.value},
                  onSelectionChanged: (selection) => setState(
                    () => _priority = DebtPriority.fromValue(selection.first),
                  ),
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _noteController,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 200,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Nota (opcional)',
                    hintText: 'Detalles del acuerdo, a cuotas, etc.',
                    prefixIcon: Icon(Icons.sticky_note_2_outlined),
                  ),
                ),
                const SizedBox(height: 8),

                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _error!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),

                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      widget.debtId == null ? 'Guardar deuda' : 'Guardar cambios',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
