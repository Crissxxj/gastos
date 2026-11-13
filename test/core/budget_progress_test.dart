import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/budget_progress.dart';

void main() {
  group('BudgetProgress', () {
    test('calcula el porcentaje gastado', () {
      const progress = BudgetProgress(spentCents: 8000, limitCents: 10000);
      expect(progress.percent, closeTo(80, 0.001));
    });

    test('sin límite el porcentaje es 0 y no hay alertas', () {
      const progress = BudgetProgress(spentCents: 5000, limitCents: 0);
      expect(progress.percent, 0);
      expect(progress.isCaution, isFalse);
      expect(progress.reachedWarning, isFalse);
      expect(progress.isExceeded, isFalse);
      expect(progress.status, BudgetStatus.ok);
    });

    test('avisa en el 80 % exacto (no antes)', () {
      expect(
        const BudgetProgress(spentCents: 7999, limitCents: 10000).reachedWarning,
        isFalse,
      );
      expect(
        const BudgetProgress(spentCents: 8000, limitCents: 10000).reachedWarning,
        isTrue,
      );
    });

    test('la barra pasa a amarillo en el 70 %', () {
      expect(
        const BudgetProgress(spentCents: 6999, limitCents: 10000).isCaution,
        isFalse,
      );
      expect(
        const BudgetProgress(spentCents: 7000, limitCents: 10000).isCaution,
        isTrue,
      );
    });

    test('el exceso se detecta al llegar al 100 %', () {
      expect(
        const BudgetProgress(spentCents: 9999, limitCents: 10000).isExceeded,
        isFalse,
      );
      expect(
        const BudgetProgress(spentCents: 10000, limitCents: 10000).isExceeded,
        isTrue,
      );
      expect(
        const BudgetProgress(spentCents: 15000, limitCents: 10000).isExceeded,
        isTrue,
      );
    });

    test('los estados siguen la prioridad ok < caution < warning < exceeded', () {
      expect(
        const BudgetProgress(spentCents: 1000, limitCents: 10000).status,
        BudgetStatus.ok,
      );
      expect(
        const BudgetProgress(spentCents: 7500, limitCents: 10000).status,
        BudgetStatus.caution,
      );
      expect(
        const BudgetProgress(spentCents: 8500, limitCents: 10000).status,
        BudgetStatus.warning,
      );
      expect(
        const BudgetProgress(spentCents: 12000, limitCents: 10000).status,
        BudgetStatus.exceeded,
      );
    });
  });
}
