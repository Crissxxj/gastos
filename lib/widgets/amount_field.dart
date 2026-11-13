import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants.dart';

/// Filtro de entrada del monto: solo dígitos, un separador decimal y hasta
/// 2 decimales (§7.2 y NOTAS.md §4).
class MoneyInputFormatter extends TextInputFormatter {
  MoneyInputFormatter();

  static final RegExp _pattern = RegExp(r'^\d{0,9}([.,]\d{0,2})?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (_pattern.hasMatch(newValue.text)) return newValue;
    return oldValue;
  }
}

/// Campo de monto con teclado numérico y validación de error (§7.2).
class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.controller,
    this.errorText,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String? errorText;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return TextField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [MoneyInputFormatter()],
      textInputAction: TextInputAction.done,
      style: theme.textTheme.headlineSmall,
      decoration: InputDecoration(
        labelText: 'Monto',
        hintText: '0.00',
        prefixText: '${AppConstants.defaultCurrencySymbol} ',
        errorText: errorText,
        border: const OutlineInputBorder(),
      ),
    );
  }
}
