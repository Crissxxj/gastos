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

  group('Formatters.configureCurrency', () {
    tearDown(() {
      // La moneda es global: se deja como estaba.
      Formatters.configureCurrency(
        symbol: r'$',
        decimals: 2,
        symbolAfter: false,
      );
    });

    test('usa el símbolo configurado', () {
      Formatters.configureCurrency(
        symbol: '€',
        decimals: 2,
        symbolAfter: false,
      );

      expect(Formatters.money(1234), '€12,34');
      expect(Formatters.currencySymbol, '€');
    });

    test('admite el símbolo detrás del importe', () {
      Formatters.configureCurrency(
        symbol: '€',
        decimals: 2,
        symbolAfter: true,
      );

      expect(Formatters.money(1234), '12,34 €');
    });

    test('permite 0 decimales', () {
      Formatters.configureCurrency(
        symbol: r'$',
        decimals: 0,
        symbolAfter: false,
      );

      expect(Formatters.money(1234), r'$12');
      expect(Formatters.money(1239), r'$12');
      expect(Formatters.money(123456), r'$1.234');
    });

    test('permite 1 decimal', () {
      Formatters.configureCurrency(
        symbol: r'$',
        decimals: 1,
        symbolAfter: false,
      );

      expect(Formatters.money(1234), r'$12,3');
      expect(Formatters.money(1230), r'$12,3');
    });

    test('un símbolo vacío usa el de por defecto', () {
      Formatters.configureCurrency(
        symbol: '   ',
        decimals: 2,
        symbolAfter: false,
      );

      expect(Formatters.currencySymbol, r'$');
    });
  });

  group('Formatters.parseCents', () {    test('convierte el texto a centavos con aritmética entera', () {
      expect(Formatters.parseCents('12'), 1200);
      expect(Formatters.parseCents('12.34'), 1234);
      expect(Formatters.parseCents('12,34'), 1234);
      expect(Formatters.parseCents('12.5'), 1250);
      expect(Formatters.parseCents('0.05'), 5);
      expect(Formatters.parseCents('0.70'), 70);
      expect(Formatters.parseCents('  8.75 '), 875);
    });

    test('rechaza entradas que no son un monto válido', () {
      expect(Formatters.parseCents(''), isNull);
      expect(Formatters.parseCents('   '), isNull);
      expect(Formatters.parseCents('abc'), isNull);
      expect(Formatters.parseCents('-5'), isNull);
      expect(Formatters.parseCents('1.2.3'), isNull);
      expect(Formatters.parseCents('1,2,3'), isNull);
      // 3 decimales: no se admiten separadores de miles.
      expect(Formatters.parseCents('1.234'), isNull);
    });

    test('ida y vuelta con centsToInput', () {
      expect(Formatters.centsToInput(1234), '12.34');
      expect(Formatters.centsToInput(5), '0.05');
      expect(Formatters.parseCents(Formatters.centsToInput(70)), 70);
    });
  });
}
