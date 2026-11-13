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
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Inicio'), findsWidgets);
    expect(find.text('Historial'), findsWidgets);
    expect(find.text('Estadísticas'), findsWidgets);
    expect(find.text('Presupuestos'), findsWidgets);

    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Historial'), findsOneWidget);

    // Drift usa timers internos para limpiar sus stream queries: hay que
    // cerrar la base de datos dentro del test (`runAsync` porque el reloj fake
    // no avanza durante un `await`).
    await tester.runAsync(database.close);
  });
}
