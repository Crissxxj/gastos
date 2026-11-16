import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/app.dart';
import 'package:gastos/data/database.dart';
import 'package:gastos/providers/database_provider.dart';

void main() {
  testWidgets('La app abre con las 4 pestañas y navega entre ellas', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: const GastosApp(),
      ),
    );
    await _settle(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Inicio'), findsWidgets);
    expect(find.text('Historial'), findsWidgets);
    expect(find.text('Estadísticas'), findsWidgets);
    expect(find.text('Presupuestos'), findsWidgets);

    await tester.tap(find.text('Historial'));
    await _settle(tester);

    expect(find.widgetWithText(AppBar, 'Historial'), findsOneWidget);

    // Desmonta el árbol y drena el reloj fake: drift agenda un
    // `Timer.run` al cancelar sus stream queries y `close()` espera a esos
    // timers.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(database.close);
  });
}

/// Avanza el reloj fake unas cuantas veces.
///
/// No se usa `pumpAndSettle` porque los indicadores de progreso animan de
/// forma indefinida.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }
}
