import 'package:flutter/material.dart';

import '../../widgets/empty_state.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Historial')),
      body: const EmptyState(
        icon: Icons.history,
        title: 'Sin movimientos',
        message:
            'Aquí aparecerán todos tus movimientos, agrupados por día y con '
            'filtros por tipo y categoría.',
      ),
    );
  }
}
