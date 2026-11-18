import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/app.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void main() {
  testWidgets('Con sesión, la app abre con las 4 pestañas y navega', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    final harness = TestHarness();
    await harness.seedCategories();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: harness.container(),
        child: const GastosApp(),
      ),
    );
    await settle(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Inicio'), findsWidgets);
    expect(find.text('Historial'), findsWidgets);
    expect(find.text('Estadísticas'), findsWidgets);
    expect(find.text('Presupuestos'), findsWidgets);

    await tester.tap(find.text('Historial'));
    await settle(tester);

    expect(find.widgetWithText(AppBar, 'Historial'), findsOneWidget);

    // Desmonta el árbol y cancela los streams.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}

/// Avanza el reloj unas cuantas veces.
///
/// No se usa `pumpAndSettle` porque los indicadores de progreso animan de
/// forma indefinida.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }
}
