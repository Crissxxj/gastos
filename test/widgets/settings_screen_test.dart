import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/data/database.dart';
import 'package:gastos/providers/database_provider.dart';
import 'package:gastos/providers/settings_provider.dart';
import 'package:gastos/screens/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
  });

  /// Avanza el reloj fake para que los streams entreguen los datos.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pumpSettings(WidgetTester tester) async {
    tester.view.physicalSize = const Size(500, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await settle(tester);
  }

  /// Desmonta el árbol y cierra la base de datos.
  Future<void> teardownTree(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  }

  testWidgets('muestra las secciones de ajustes', (tester) async {
    await pumpSettings(tester);

    expect(find.text('Ajustes'), findsOneWidget);
    expect(find.text('Moneda'), findsOneWidget);
    expect(find.text('Apariencia'), findsOneWidget);
    expect(find.text('Datos'), findsOneWidget);
    expect(find.text('Acerca de'), findsOneWidget);

    expect(find.text('Exportar a CSV'), findsOneWidget);
    expect(find.text('Borrar todos los datos'), findsOneWidget);
    expect(find.text('Del sistema'), findsOneWidget);

    await teardownTree(tester);
  });

  testWidgets('cambiar el tema guarda el ajuste', (tester) async {
    await pumpSettings(tester);

    await tester.tap(find.text('Oscuro'));
    await settle(tester);

    expect(container.read(themeModeProvider), ThemeMode.dark);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'dark');

    await teardownTree(tester);
  });

  testWidgets('borrar los datos pide confirmación dos veces', (tester) async {
    await pumpSettings(tester);

    await tester.tap(find.text('Borrar todos los datos'));
    await settle(tester);

    expect(find.text('¿Borrar todos los datos?'), findsOneWidget);

    await tester.tap(find.text('Continuar'));
    await settle(tester);

    expect(find.text('¿Seguro?'), findsOneWidget);

    // Cancelar no borra nada.
    await tester.tap(find.text('Cancelar'));
    await settle(tester);

    expect(find.text('¿Seguro?'), findsNothing);

    await teardownTree(tester);
  });
}
