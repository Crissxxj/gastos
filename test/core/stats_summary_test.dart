import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/stats_summary.dart';

void main() {
  group('StatsSummary.categoryShares', () {
    test('devuelve las categorías ordenadas de mayor a menor gasto', () {
      final shares = StatsSummary.categoryShares({'1': 1000, '2': 5000, '3': 2500});

      expect(shares.map((s) => s.categoryId), ['2', '3', '1']);
      expect(shares.map((s) => s.cents), [5000, 2500, 1000]);
    });

    test('los porcentajes suman exactamente 100', () {
      final shares = StatsSummary.categoryShares({'1': 333, '2': 333, '3': 334});

      expect(shares.fold<int>(0, (sum, s) => sum + s.percent), 100);
    });

    test('corrige el redondeo repartiendo de una en una', () {
      final shares = StatsSummary.categoryShares({'1': 333, '2': 333, '3': 334});

      expect(shares[0].percent, 34);
      expect(shares[1].percent, 33);
      expect(shares[2].percent, 33);
    });

    test('una sola categoría es el 100 %', () {
      final shares = StatsSummary.categoryShares({'7': 12345});

      expect(shares.single.categoryId, '7');
      expect(shares.single.percent, 100);
      expect(shares.single.cents, 12345);
    });

    test('descarta las categorías sin gasto', () {
      final shares = StatsSummary.categoryShares({'1': 1000, '2': 0});

      expect(shares.map((s) => s.categoryId), ['1']);
      expect(shares.single.percent, 100);
    });

    test('sin gastos no hay partes', () {
      expect(StatsSummary.categoryShares({}), isEmpty);
      expect(StatsSummary.categoryShares({'1': 0}), isEmpty);
    });

    test('mantiene la suma de 100 con muchas categorías', () {
      final spending = {
        for (var i = 1; i <= 7; i++) i.toString(): i * 137,
      };

      final shares = StatsSummary.categoryShares(spending);

      expect(shares.fold<int>(0, (sum, s) => sum + s.percent), 100);
      expect(shares.first.percent, greaterThan(shares.last.percent));
    });
  });

  group('StatsSummary.topCategory', () {
    test('devuelve la categoría con más gasto', () {
      final top = StatsSummary.topCategory({'1': 1000, '2': 9000, '3': 500});

      expect(top, isNotNull);
      expect(top!.categoryId, '2');
      expect(top.cents, 9000);
      // 9000 de 10500 son el 86 %; al corregir el redondeo de las otras dos
      // (10 % y 5 %, que suman 101) queda en 85 %.
      expect(top.percent, 85);
    });

    test('sin gastos no hay categoría principal', () {
      expect(StatsSummary.topCategory({}), isNull);
    });
  });
}
