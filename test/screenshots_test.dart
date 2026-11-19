import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/core/theme.dart';
import 'package:gastos/data/models.dart';
import 'package:gastos/screens/add_transaction/add_transaction_screen.dart';
import 'package:gastos/screens/budgets/budgets_screen.dart';
import 'package:gastos/screens/categories/categories_screen.dart';
import 'package:gastos/screens/debts/debt_form_screen.dart';
import 'package:gastos/screens/debts/debts_screen.dart';
import 'package:gastos/screens/history/history_screen.dart';
import 'package:gastos/screens/home/home_screen.dart';
import 'package:gastos/screens/login/login_screen.dart';
import 'package:gastos/screens/settings/settings_screen.dart';
import 'package:gastos/screens/stats/stats_screen.dart';
import 'package:gastos/widgets/empty_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// Genera capturas PNG de cada pantalla para revisar el aspecto visual.
///
/// Además de servir para revisar el diseño, este test **falla si alguna
/// pantalla se desborda** (por ejemplo, textos largos con letra grande), así
/// que protege contra los "elementos raros" (Fase 11).
///
/// Las capturas van a la carpeta temporal del sistema (o a la que se indique
/// en la variable de entorno `GASTOS_SHOTS`).
void main() {
  final outDir =
      Platform.environment['GASTOS_SHOTS'] ??
      '${Directory.systemTemp.path}${Platform.pathSeparator}gastos_capturas';

  setUpAll(() {
    Directory(outDir).createSync(recursive: true);
    // ignore: avoid_print
    print('Capturas en: $outDir');
  });

  /// Captura la pantalla actual en un PNG.
  Future<void> capture(WidgetTester tester, String name) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('shot')),
    );
    // `toImage` necesita el bucle real de eventos: dentro de `runAsync`.
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('$outDir\\$name.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  /// Monta una pantalla con el tamaño de un teléfono y la captura.
  Future<void> shoot(
    WidgetTester tester,
    String name,
    Widget child,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('shot'),
        child: child,
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await capture(tester, name);
  }

  testWidgets('capturas de todas las pantallas', (tester) async {
    SharedPreferences.setMockInitialValues({});

    final harness = TestHarness();
    await harness.seedCategories();
    final container = harness.container();

    // Datos de ejemplo: movimientos, presupuesto y deudas.
    final comida = await harness.categoryId('Comida');
    final transporte = await harness.categoryId('Transporte');
    final mesada = await harness.categoryId('Mesada', TransactionType.income);

    await harness.transactions.create(
      amountCents: 1250,
      type: TransactionType.expense,
      categoryId: comida,
      date: DateTime.now(),
      note: 'Almuerzo con amigos',
    );
    await harness.transactions.create(
      amountCents: 32000,
      type: TransactionType.expense,
      categoryId: transporte,
      date: DateTime.now().subtract(const Duration(days: 1)),
      note: 'Bencina',
    );
    await harness.transactions.create(
      amountCents: 120000,
      type: TransactionType.income,
      categoryId: mesada,
      date: DateTime.now().subtract(const Duration(days: 2)),
      note: 'Quincena',
    );
    await harness.budgets.upsert(
      categoryId: comida,
      month: DateTime.now(),
      limitCents: 50000,
    );

    await harness.debts.create(
      name: 'María (hermana)',
      totalCents: 45000,
      dueDate: DateTime.now().add(const Duration(days: 3)),
      priority: DebtPriority.high,
      note: 'Me debe de la compra del mes',
    );
    await harness.debts.create(
      name: 'Tienda del barrio',
      totalCents: 12500,
      dueDate: DateTime.now().subtract(const Duration(days: 5)),
      priority: DebtPriority.medium,
    );
    await harness.debts.create(
      name: 'Carlos (amigo)',
      totalCents: 8000,
      dueDate: DateTime.now().add(const Duration(days: 20)),
      priority: DebtPriority.low,
    );
    final pagada = await harness.debts.create(
      name: 'Librería',
      totalCents: 3000,
      dueDate: DateTime.now().subtract(const Duration(days: 10)),
      priority: DebtPriority.low,
    );
    await harness.debts.setPaid(pagada, true);

    Future<void> shootScreen(String name, Widget screen) => shoot(
          tester,
          name,
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.light,
              home: screen,
            ),
          ),
        );

    // 1. Login
    await shoot(
      tester,
      '01_login',
      MaterialApp(
        theme: AppTheme.light,
        home: const LoginScreen(),
      ),
    );

    // 2. Inicio con datos
    await shootScreen('02_inicio', const HomeScreen());

    // 3. Historial
    await shootScreen('03_historial', const HistoryScreen());

    // 4. Estadísticas
    await shootScreen('04_estadisticas', const StatsScreen());

    // 5. Presupuestos
    await shootScreen('05_presupuestos', const BudgetsScreen());

    // 6. Categorías
    await shootScreen('06_categorias', const CategoriesScreen());

    // 7. Deudas
    await shootScreen('07_deudas', const DebtsScreen());

    // 8. Formulario de deuda
    await shootScreen('08_form_deuda', const DebtFormScreen());

    // 9. Ajustes
    await shootScreen('09_ajustes', const SettingsScreen());

    // 10. Formulario de movimiento
    await shootScreen('10_form_movimiento', const AddTransactionScreen());

    // 11. Estado de error de la nube (simula sin conexión)
    await shoot(
      tester,
      '11_error',
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: CloudErrorState(onRetry: () {}),
        ),
      ),
    );

    container.dispose();
  });
}
