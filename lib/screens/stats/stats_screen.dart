import 'package:flutter/material.dart';

import '../../widgets/empty_state.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Estadísticas')),
      body: const EmptyState(
        icon: Icons.pie_chart_outline,
        title: 'Sin datos para mostrar',
        message:
            'Registra movimientos y aquí verás los gráficos de gastos por '
            'categoría e ingresos frente a gastos.',
      ),
    );
  }
}
