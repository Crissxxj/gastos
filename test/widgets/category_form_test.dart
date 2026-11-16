import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/data/database.dart';
import 'package:gastos/data/repositories/category_repository.dart';
import 'package:gastos/providers/database_provider.dart';
import 'package:gastos/screens/categories/category_form_screen.dart';

void main() {
  late AppDatabase db;
  late CategoryRepository categories;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    categories = CategoryRepository(db);
  });

  /// Abre el formulario de categoría sobre una ruta propia, para que el `pop`
  /// del guardado tenga a dónde volver.
  Future<void> openForm(
    WidgetTester tester, {
    int? categoryId,
    TransactionType type = TransactionType.expense,
  }) async {
    // Pantalla alta para que quepan el grid de iconos y el botón de guardar.
    tester.view.physicalSize = const Size(500, 1600);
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
                    builder: (_) => CategoryFormScreen(
                      categoryId: categoryId,
                      type: type,
                    ),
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

  /// Cierra el foco y desmonta el árbol antes de cerrar la base de datos.
  Future<void> teardownTree(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  }

  testWidgets('crea una categoría nueva', (tester) async {
    await openForm(tester);

    await tester.enterText(find.byType(TextField), 'Mascotas');
    await tester.tap(find.text('Crear categoría'));
    await tester.pumpAndSettle();

    final created = await categories.getByType(TransactionType.expense);
    expect(created.map((c) => c.name), contains('Mascotas'));

    await teardownTree(tester);
  });

  testWidgets('pide un nombre si está vacío', (tester) async {
    await openForm(tester);

    await tester.tap(find.text('Crear categoría'));
    await tester.pump();

    expect(find.text('Escribe un nombre para la categoría'), findsOneWidget);
    expect(await categories.getAll(), hasLength(12));

    await teardownTree(tester);
  });

  testWidgets('avisa si el nombre ya existe en el mismo tipo', (tester) async {
    await openForm(tester);

    await tester.enterText(find.byType(TextField), 'Comida');
    await tester.tap(find.text('Crear categoría'));
    await tester.pumpAndSettle();

    expect(find.text('Ya existe una categoría llamada "Comida"'), findsOneWidget);
    expect(await categories.getAll(), hasLength(12));

    await teardownTree(tester);
  });

  testWidgets('el mismo nombre sí puede existir en otro tipo', (tester) async {
    await openForm(tester, type: TransactionType.income);

    await tester.enterText(find.byType(TextField), 'Comida');
    await tester.tap(find.text('Crear categoría'));
    await tester.pumpAndSettle();

    final income = await categories.getByType(TransactionType.income);
    expect(income.map((c) => c.name), contains('Comida'));

    await teardownTree(tester);
  });

  testWidgets('se puede elegir icono y color', (tester) async {
    await openForm(tester);

    await tester.tap(find.byIcon(Icons.pets));
    await tester.pump();

    // El icono elegido se ve en la vista previa.
    expect(
      find.descendant(
        of: find.byType(CircleAvatar),
        matching: find.byIcon(Icons.pets),
      ),
      findsOneWidget,
    );

    // Y el color elegido se aplica a la vista previa.
    final nuevoColor = CategoryVisuals.colorPalette[4];
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).color == nuevoColor,
      ),
    );
    await tester.pump();

    final preview = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(preview.backgroundColor, nuevoColor.withValues(alpha: 0.18));

    await teardownTree(tester);
  });

  testWidgets('la categoría "Otros" es de solo lectura y no se puede borrar', (
    tester,
  ) async {
    final other = await categories.findOther(TransactionType.expense);
    await openForm(tester, categoryId: other!.id);

    final nameField = tester.widget<TextField>(find.byType(TextField));
    expect(nameField.readOnly, isTrue);
    expect(find.text('Eliminar categoría'), findsNothing);
    expect(find.text('Guardar cambios'), findsOneWidget);

    await teardownTree(tester);
  });

  testWidgets('una categoría normal muestra el botón de eliminar', (
    tester,
  ) async {
    final comida = (await categories.getByType(TransactionType.expense))
        .firstWhere((c) => c.name == 'Comida');
    await openForm(tester, categoryId: comida.id);

    expect(find.text('Eliminar categoría'), findsOneWidget);
    expect(find.text('Guardar cambios'), findsOneWidget);

    await teardownTree(tester);
  });
}
