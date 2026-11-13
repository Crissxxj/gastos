import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../widgets/empty_state.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Inicio')),
      body: const EmptyState(
        icon: Icons.receipt_long,
        title: 'Todavía no hay movimientos',
        message:
            'Registra tu primer gasto o ingreso y verás aquí el resumen de tus '
            'finanzas del mes.',
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/movimiento/nuevo'),
        tooltip: 'Agregar movimiento',
        child: const Icon(Icons.add),
      ),
    );
  }
}
