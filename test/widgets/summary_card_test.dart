import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/widgets/summary_card.dart';

void main() {
  /// Monta la tarjeta y devuelve el color con el que se pinta el balance.
  Future<Color?> balanceColor(
    WidgetTester tester, {
    required int incomeCents,
    required int expenseCents,
    required String balanceText,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SummaryCard(
            incomeCents: incomeCents,
            expenseCents: expenseCents,
          ),
        ),
      ),
    );

    final balance = tester.widget<Text>(find.text(balanceText));
    return balance.style?.color;
  }

  testWidgets('muestra ingresos, gastos y balance formateados', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SummaryCard(incomeCents: 123456, expenseCents: 7890),
        ),
      ),
    );

    expect(find.text('Ingresos'), findsOneWidget);
    expect(find.text('Gastos'), findsOneWidget);
    expect(find.text('Balance'), findsOneWidget);

    expect(find.text(r'$1.234,56'), findsOneWidget);
    expect(find.text(r'$78,90'), findsOneWidget);
    // Balance = 123456 - 7890 = 115566 centavos.
    expect(find.text(r'$1.155,66'), findsOneWidget);
  });

  testWidgets('el balance positivo se pinta de verde', (tester) async {
    final color = await balanceColor(
      tester,
      incomeCents: 10000,
      expenseCents: 2500,
      balanceText: r'$75,00',
    );

    expect(color, AppConstants.incomeColor);
  });

  testWidgets('el balance negativo se pinta de rojo', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SummaryCard(incomeCents: 2500, expenseCents: 10000),
        ),
      ),
    );

    final scheme = Theme.of(
      tester.element(find.byType(SummaryCard)),
    ).colorScheme;
    final balance = tester.widget<Text>(find.text(r'-$75,00'));

    expect(balance.style?.color, scheme.error);
  });

  testWidgets('el balance cero se pinta con el color del texto', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SummaryCard(incomeCents: 5000, expenseCents: 5000)),
      ),
    );

    final scheme = Theme.of(
      tester.element(find.byType(SummaryCard)),
    ).colorScheme;
    final balance = tester.widget<Text>(find.text(r'$0,00'));

    expect(balance.style?.color, scheme.onSurface);
  });

  testWidgets('los ingresos se pintan de verde y los gastos de rojo', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SummaryCard(incomeCents: 10000, expenseCents: 4000),
        ),
      ),
    );

    final scheme = Theme.of(
      tester.element(find.byType(SummaryCard)),
    ).colorScheme;

    final income = tester.widget<Text>(find.text(r'$100,00'));
    final expense = tester.widget<Text>(find.text(r'$40,00'));

    expect(income.style?.color, AppConstants.incomeColor);
    expect(expense.style?.color, scheme.error);
  });
}
