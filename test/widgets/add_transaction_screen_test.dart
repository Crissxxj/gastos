import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/data/database.dart';
import 'package:gastos/providers/database_provider.dart';
import 'package:gastos/screens/add_transaction/add_transaction_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  /// Abre la pantalla de alta sobre una ruta propia, para que el `pop` del
  /// guardado tenga a dónde volver.
  Future<void> openScreen(WidgetTester tester) async {
    // Pantalla alta para que el botón "Guardar" quepa sin desplazamiento.
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const AddTransactionScreen(),
                  ),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
  }

  /// Cierra el foco, desmonta el árbol y cierra la base de datos.
  ///
  /// El orden importa: al cancelar los stream providers, drift agenda un
  /// `Timer.run` en el reloj **fake** de `testWidgets`; ese timer debe
  /// dispararse (haciendo avanzar el reloj) antes de cerrar la base, porque
  /// `close()` espera a esos timers pendientes.
  Future<void> teardownTree(WidgetTester tester) async {
    // El cursor parpadeante del campo de monto deja un timer pendiente.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();

    // Desmonta el árbol: se cancelan los stream providers de Riverpod.
    await tester.pumpWidget(const SizedBox.shrink());

    // Un `pump` con duración hace avanzar el reloj fake y dispara los
    // timers de limpieza de drift.
    await tester.pump(const Duration(milliseconds: 1));

    // Con los timers ya drenados, la base se puede cerrar. `runAsync` evita
    // que el reloj fake se congele durante el `await`.
    await tester.runAsync(db.close);
  }

  testWidgets('muestra un error si el monto no es mayor que cero', (
    tester,
  ) async {
    await openScreen(tester);

    await tester.enterText(find.byType(TextField).first, '0');
    await tester.tap(find.text('Guardar'));
    await tester.pump();

    expect(find.text('Ingresa un monto mayor que 0'), findsOneWidget);
    expect(await db.select(db.transactions).get(), isEmpty);

    await teardownTree(tester);
  });

  testWidgets('guarda el movimiento con el monto en centavos', (tester) async {
    await openScreen(tester);

    await tester.enterText(find.byType(TextField).first, '12.34');
    await tester.tap(find.text('Guardar'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final rows = await db.select(db.transactions).get();
    expect(rows.length, 1);
    expect(rows.single.amountCents, 1234);
    expect(rows.single.type, 'expense');

    final now = DateTime.now();
    expect(rows.single.date, DateTime(now.year, now.month, now.day));

    await teardownTree(tester);
  });

  testWidgets('cambiar a Ingreso filtra las categorías de gasto', (
    tester,
  ) async {
    await openScreen(tester);

    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('Mesada'), findsNothing);

    await tester.tap(find.text('Ingreso'));
    await tester.pumpAndSettle();

    expect(find.text('Mesada'), findsOneWidget);
    expect(find.text('Comida'), findsNothing);

    await teardownTree(tester);
  });
}
