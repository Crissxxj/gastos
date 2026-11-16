import 'package:flutter/material.dart';

import '../core/constants.dart';

/// Selector de icono: el set fijo de 30 iconos de Material (§7.6).
///
/// Se trabaja con el `codePoint` porque es lo que se persiste en la base de
/// datos (ver NOTAS.md §3).
class IconPicker extends StatelessWidget {
  const IconPicker({
    super.key,
    required this.selectedCode,
    required this.onSelected,
  });

  /// `codePoint` del icono seleccionado.
  final int selectedCode;

  /// Se llama con el `codePoint` del icono elegido.
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final icon in CategoryVisuals.iconSet)
          _IconOption(
            icon: icon,
            selected: icon.codePoint == selectedCode,
            onTap: () => onSelected(icon.codePoint),
          ),
      ],
    );
  }
}

/// Un icono del set con su estado de selección.
class _IconOption extends StatelessWidget {
  const _IconOption({
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: selected
              ? theme.colorScheme.secondaryContainer
              : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? theme.colorScheme.secondary
                : theme.colorScheme.outlineVariant,
          ),
        ),
        child: Icon(
          icon,
          size: 24,
          color: selected
              ? theme.colorScheme.onSecondaryContainer
              : theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
