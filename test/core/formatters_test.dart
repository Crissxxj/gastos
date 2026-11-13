import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/formatters.dart';

void main() {
  group('Formatters.money', () {
    test('formatea centavos con el símbolo por defecto', () {
      expect(Formatters.money(0), r'$0,00');
      expect(Formatters.money(5), r'$0,05');
      expect(Formatters.money(100), r'$1,00');
      expect(Formatters.money(123456), r'$1.234,56');
    });

    test('admite el símbolo al final', () {
      expect(
        Formatters.money(123456, symbol: 'USD', symbolAfter: true),
        '1.234,56 USD',
      );
    });

    test('usa aritmética entera, sin errores de coma flotante', () {
      expect(Formatters.money(999999999), r'$9.999.999,99');
      expect(Formatters.money(10), r'$0,10');
      expect(Formatters.money(70), r'$0,70');
    });

    test('admite montos negativos (balance en rojo)', () {
      expect(Formatters.money(-250), r'-$2,50');
    });
  });
}
