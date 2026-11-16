import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/budget_progress.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/widgets/budget_progress_bar.dart';

void main() {
  /// Color con el que se pinta la barra.
  Color barColor(WidgetTester tester) {
    final indicator = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    return indicator.valueColor!.value ?? Colors.black;
  }

  testWidgets('la barra es verde por debajo del 70 %', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: BudgetProgressBar(spentCents: 6000, limitCents: 10000)),
      ),
    );

    final scheme = Theme.of(tester.element(find.byType(BudgetProgressBar))).colorScheme;
    expect(barColor(tester), AppConstants.incomeColor);
    expect(scheme.error, isNot(AppConstants.incomeColor));

    expect(find.text(r'$60,00 de $100,00 (60 %)'), findsOneWidget);
  });

  testWidgets('la barra es amarilla entre el 70 % y el 99 %', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: BudgetProgressBar(spentCents: 8000, limitCents: 10000)),
      ),
    );

    expect(barColor(tester), const Color(0xFFF9A825));
    expect(find.text(r'$80,00 de $100,00 (80 %)'), findsOneWidget);
  });

  testWidgets('la barra es roja desde el 100 %', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: BudgetProgressBar(spentCents: 12000, limitCents: 10000)),
      ),
    );

    final scheme = Theme.of(
      tester.element(find.byType(BudgetProgressBar)),
    ).colorScheme;
    expect(barColor(tester), scheme.error);
    expect(find.text(r'$120,00 de $100,00 (120 %)'), findsOneWidget);
  });

  testWidgets('la barra no supera el 100 % de ancho', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: BudgetProgressBar(spentCents: 50000, limitCents: 10000)),
      ),
    );

    final indicator = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(indicator.value, 1.0);
  });

  test('el color depende del estado del presupuesto', () {
    final scheme = ColorScheme.fromSeed(seedColor: Colors.teal);

    Color colorFor(int spent) => BudgetProgressBar.colorFor(
      BudgetProgress(spentCents: spent, limitCents: 10000),
      scheme,
    );

    expect(colorFor(1000), AppConstants.incomeColor);
    expect(colorFor(7000), const Color(0xFFF9A825));
    expect(colorFor(8000), const Color(0xFFF9A825));
    expect(colorFor(10000), scheme.error);
    expect(colorFor(20000), scheme.error);
  });
}
