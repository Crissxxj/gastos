import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/app.dart';

void main() {
  testWidgets('La app abre con las 4 pestañas y navega entre ellas', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: GastosApp()));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Inicio'), findsWidgets);
    expect(find.text('Historial'), findsWidgets);
    expect(find.text('Estadísticas'), findsWidgets);
    expect(find.text('Presupuestos'), findsWidgets);

    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Historial'), findsOneWidget);
  });
}
