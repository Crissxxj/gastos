import 'package:flutter/material.dart';

import '../core/constants.dart';

/// Selector de color: la paleta fija de 12 colores (§7.6).
class ColorPicker extends StatelessWidget {
  const ColorPicker({
    super.key,
    required this.selectedValue,
    required this.onSelected,
  });

  /// Valor ARGB (de 32 bits) del color seleccionado.
  final int selectedValue;

  /// Se llama con el valor ARGB del color elegido.
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final color in CategoryVisuals.colorPalette)
          _ColorOption(
            color: color,
            selected: CategoryVisuals.colorToValue(color) == selectedValue,
            onTap: () => onSelected(CategoryVisuals.colorToValue(color)),
            checkColor: theme.colorScheme.surface,
          ),
      ],
    );
  }
}

/// Una muestra de color con su estado de selección.
class _ColorOption extends StatelessWidget {
  const _ColorOption({
    required this.color,
    required this.selected,
    required this.onTap,
    required this.checkColor,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final Color checkColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? theme.colorScheme.onSurface : Colors.transparent,
            width: 3,
          ),
        ),
        child: selected
            ? Icon(Icons.check, size: 20, color: checkColor)
            : null,
      ),
    );
  }
}
