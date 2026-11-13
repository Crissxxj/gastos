import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../data/database.dart';

/// Chip de categoría con su icono y su color (§7.2).
class CategoryChip extends StatelessWidget {
  const CategoryChip({
    super.key,
    required this.category,
    required this.selected,
    required this.onSelected,
  });

  final Category category;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = CategoryVisuals.colorFromValue(category.colorValue);

    return FilterChip(
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: false,
      avatar: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.18),
        child: Icon(
          CategoryVisuals.iconFromCode(category.iconCode),
          size: 16,
          color: color,
        ),
      ),
      label: Text(category.name),
      selectedColor: theme.colorScheme.secondaryContainer,
      side: BorderSide(
        color: selected
            ? theme.colorScheme.secondary
            : theme.colorScheme.outlineVariant,
      ),
    );
  }
}
