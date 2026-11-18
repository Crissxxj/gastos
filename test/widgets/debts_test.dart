import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/data/models.dart';
import 'package:gastos/data/repositories/debt_repository.dart';
import 'package:gastos/screens/home/home_screen.dart';
import 'package:gastos/widgets/transaction_tile.dart';

import '../support/fakes.dart';

void main() {
  group('Debt (modelo)', () {
    final today = DateTime(2026, 11, 17);

    test('estado: pagada, vencida o pendiente', () {
      final paid = Debt(
        id: 'd1',
        name: 'María',
        totalCents: 1000,
        dueDate: DateTime(2026, 11, 10),
        priority: DebtPriority.low,
        paid: true,
      );
      expect(paid.status(today), DebtStatus.paid);
      expect(paid.daysRemaining(today), 0);

      final overdue = Debt(
        id: 'd2',
        name: 'Tienda',
        totalCents: 5000,
        dueDate: DateTime(2026, 11, 10),
        priority: DebtPriority.high,
      );
      expect(overdue.status(today), DebtStatus.overdue);
      expect(overdue.daysRemaining(today), -7);

      final pending = Debt(
        id: 'd3',
        name: 'Banco',
        totalCents: 20000,
        dueDate: DateTime(2026, 11, 20),
        priority: DebtPriority.medium,
      );
      expect(pending.status(today), DebtStatus.pending);
      expect(pending.daysRemaining(today), 3);

      // Vence hoy sigue siendo pendiente (no vencida).
      final todayDue = Debt(
        id: 'd4',
        name: 'Amigo',
        totalCents: 100,
        dueDate: DateTime(2026, 11, 17),
        priority: DebtPriority.low,
      );
      expect(todayDue.status(today), DebtStatus.pending);
      expect(todayDue.daysRemaining(today), 0);
    });
  });

  group('InMemoryDebtRepository', () {
    late TestHarness harness;
    final today = DateTime.now();

    setUp(() => harness = TestHarness());

    test('valida el nombre y el monto', () async {
      await expectLater(
        harness.debts.create(
          name: '   ',
          totalCents: 1000,
          dueDate: today,
          priority: DebtPriority.low,
        ),
        throwsA(isA<InvalidDebtNameException>()),
      );
      await expectLater(
        harness.debts.create(
          name: 'María',
          totalCents: 0,
          dueDate: today,
          priority: DebtPriority.low,
        ),
        throwsA(isA<InvalidDebtAmountException>()),
      );
    });

    test('ordena: no pagadas por prioridad y fecha; pagadas al final', () async {
      final lowPending = await harness.debts.create(
        name: 'Baja',
        totalCents: 1000,
        dueDate: today,
        priority: DebtPriority.low,
      );
      final highOverdue = await harness.debts.create(
        name: 'Alta',
        totalCents: 2000,
        dueDate: today.subtract(const Duration(days: 5)),
        priority: DebtPriority.high,
      );
      final mediumSoon = await harness.debts.create(
        name: 'Media',
        totalCents: 3000,
        dueDate: today.add(const Duration(days: 1)),
        priority: DebtPriority.medium,
      );
      final paidHigh = await harness.debts.create(
        name: 'Pagada',
        totalCents: 4000,
        dueDate: today,
        priority: DebtPriority.high,
      );
      await harness.debts.setPaid(paidHigh, true);

      final debts = await harness.debts.watchAll().first;

      expect(debts.map((d) => d.id).toList(), [
        highOverdue, // alta, vencida
        mediumSoon, // media
        lowPending, // baja
        paidHigh, // pagada al final
      ]);
    });

    test('editar y eliminar', () async {
      final id = await harness.debts.create(
        name: 'María',
        totalCents: 1500,
        dueDate: today,
        priority: DebtPriority.medium,
        note: 'Cuota 1',
      );

      await harness.debts.update(
        id: id,
        name: 'María',
        totalCents: 2500,
        dueDate: today.add(const Duration(days: 2)),
        priority: DebtPriority.high,
        paid: false,
        note: 'Cuota 1 y 2',
      );

      final debt = await harness.debts.getById(id);
      expect(debt?.totalCents, 2500);
      expect(debt?.priority, DebtPriority.high);
      expect(debt?.note, 'Cuota 1 y 2');

      await harness.debts.delete(id);
      expect(await harness.debts.getById(id), isNull);
    });
  });

  group('TransactionTile (botón de quitar)', () {
    late TestHarness harness;
    late ProviderContainer container;

    setUp(() async {
      harness = TestHarness();
      await harness.seedCategories();
      container = harness.container();
    });

    tearDown(() => container.dispose());

    testWidgets('el botón de quitar pide confirmación y borra', (tester) async {
      final comida = await harness.categoryId('Comida');
      final id = await harness.transactions.create(
        amountCents: 1234,
        type: TransactionType.expense,
        categoryId: comida,
        date: DateTime.now(),
      );

      tester.view.physicalSize = const Size(500, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.byType(TransactionTile), findsOneWidget);

      // Toca el botón de quitar (la X del tile).
      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();

      expect(find.text('¿Quitar el movimiento?'), findsOneWidget);

      // Confirmar.
      await tester.tap(find.text('Quitar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(await harness.transactions.getById(id), isNull);
    });
  });
}
