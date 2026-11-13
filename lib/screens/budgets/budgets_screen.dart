import 'package:flutter/material.dart';

import '../../widgets/empty_state.dart';

class BudgetsScreen extends StatelessWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Presupuestos')),
      body: const EmptyState(
        icon: Icons.savings_outlined,
        title: 'Sin presupuestos',
        message:
            'Define un límite mensual por categoría para controlar tus gastos y '
            'recibir avisos cuando te acerques al límite.',
      ),
    );
  }
}
