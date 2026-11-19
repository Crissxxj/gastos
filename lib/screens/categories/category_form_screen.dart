import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cloud_async.dart';
import '../../core/constants.dart';
import '../../data/repositories/category_repository.dart';
import '../../providers/category_providers.dart';
import '../../widgets/color_picker.dart';
import '../../widgets/icon_picker.dart';
import '../../widgets/skeleton.dart';

/// Formulario para crear o editar una categoría (§7.6).
class CategoryFormScreen extends ConsumerStatefulWidget {
  const CategoryFormScreen({
    super.key,
    this.categoryId,
    this.type = TransactionType.expense,
  });

  /// Si es `null` se crea una categoría nueva; si no, se edita la existente.
  final String? categoryId;

  /// Tipo de la categoría nueva (el de la pestaña desde la que se abre).
  final TransactionType type;

  @override
  ConsumerState<CategoryFormScreen> createState() => _CategoryFormScreenState();
}

class _CategoryFormScreenState extends ConsumerState<CategoryFormScreen> {
  final _nameController = TextEditingController();

  int _iconCode = CategoryVisuals.iconSet.first.codePoint;
  int _colorValue = CategoryVisuals.colorToValue(CategoryVisuals.colorPalette[0]);
  String? _error;
  bool _saving = false;
  bool _loading = false;
  bool _protected = false;

  bool get _isEditing => widget.categoryId != null;

  @override
  void initState() {
    super.initState();

    final id = widget.categoryId;
    if (id != null) {
      Future.microtask(() => _load(id));
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  /// Carga la categoría que se está editando.
  Future<void> _load(String id) async {
    try {
      final repository = ref.read(categoryRepositoryProvider);
      final category = await withTimeout(repository.getById(id));
      if (!mounted || category == null) return;

      setState(() {
        _loading = false;
        _nameController.text = category.name;
        _iconCode = category.iconCode;
        _colorValue = category.colorValue;
        // La categoría "Otros" está protegida y no se puede eliminar (§6).
        _protected =
            category.isDefault && category.name == CategoryVisuals.otherName;
      });
    } catch (_) {
      // Si la nube no contesta, no se deja la ruedita para siempre (Fase 11).
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'No se pudo cargar la categoría';
      });
    }
  }

  /// Guarda la categoría (nueva o editada).
  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Escribe un nombre para la categoría');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final repository = ref.read(categoryRepositoryProvider);

    try {
      if (_isEditing) {
        await repository.update(
          id: widget.categoryId!,
          name: name,
          iconCode: _iconCode,
          colorValue: _colorValue,
        );
      } else {
        await repository.create(
          name: name,
          iconCode: _iconCode,
          colorValue: _colorValue,
          type: widget.type,
        );
      }
    } on DuplicateCategoryException catch (error) {
      setState(() {
        _saving = false;
        _error = error.toString();
      });
      return;
    } on InvalidCategoryNameException catch (error) {
      setState(() {
        _saving = false;
        _error = error.toString();
      });
      return;
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar la categoría: $error')),
      );
      return;
    }

    if (mounted) Navigator.of(context).pop();
  }

  /// Elimina la categoría previa confirmación.
  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Eliminar la categoría?'),
        content: const Text(
          'Sus movimientos pasarán a la categoría "Otros" y sus presupuestos '
          'se eliminarán.',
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
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref.read(categoryRepositoryProvider).delete(widget.categoryId!);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo eliminar la categoría: $error')),
      );
      return;
    }

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = CategoryVisuals.colorFromValue(_colorValue);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar categoría' : 'Nueva categoría'),
      ),
      body: SafeArea(
        child: _loading
            ? const SkeletonList(count: 6)
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: 36,
                      backgroundColor: color.withValues(alpha: 0.18),
                      child: Icon(
                        CategoryVisuals.iconFromCode(_iconCode),
                        size: 32,
                        color: color,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _nameController,
                    maxLength: AppConstants.maxCategoryNameLength,
                    textCapitalization: TextCapitalization.sentences,
                    // La categoría "Otros" es de solo lectura: si se renombra,
                    // el reenvío de movimientos al borrar otra categoría se
                    // quedaría sin destino (ver NOTAS.md §4).
                    readOnly: _protected,
                    decoration: InputDecoration(
                      labelText: 'Nombre',
                      hintText: 'Ej.: Mascotas',
                      errorText: _error,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('Icono', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 10),
                  IgnorePointer(
                    ignoring: _protected,
                    child: IconPicker(
                      selectedCode: _iconCode,
                      onSelected: (code) => setState(() => _iconCode = code),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text('Color', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 10),
                  IgnorePointer(
                    ignoring: _protected,
                    child: ColorPicker(
                      selectedValue: _colorValue,
                      onSelected: (value) => setState(() => _colorValue = value),
                    ),
                  ),
                  const SizedBox(height: 32),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check),
                    label: Text(_isEditing ? 'Guardar cambios' : 'Crear categoría'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                  if (_isEditing && !_protected) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _saving ? null : _delete,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Eliminar categoría'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.colorScheme.error,
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
