import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/core/formatters.dart';
import 'package:gastos/providers/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    // La moneda es global: se deja como estaba.
    Formatters.configureCurrency(
      symbol: AppConstants.defaultCurrencySymbol,
      decimals: 2,
      symbolAfter: false,
    );
  });

  test('carga los ajustes por defecto si no hay nada guardado', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    // La carga de las preferencias es asíncrona.
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final settings = container.read(settingsProvider);

    expect(settings.currencySymbol, r'$');
    expect(settings.decimalDigits, 2);
    expect(settings.symbolAfter, isFalse);
    expect(settings.themeMode, ThemeMode.system);
  });

  test('guarda y recupera los ajustes', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(settingsProvider.notifier).save(
      const AppSettings(
        currencySymbol: '€',
        decimalDigits: 0,
        symbolAfter: true,
        themeMode: ThemeMode.dark,
      ),
    );

    final settings = container.read(settingsProvider);

    expect(settings.currencySymbol, '€');
    expect(settings.decimalDigits, 0);
    expect(settings.symbolAfter, isTrue);
    expect(settings.themeMode, ThemeMode.dark);
  });

  test('los ajustes se guardan en las preferencias', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container
        .read(settingsProvider.notifier)
        .setThemeMode(ThemeMode.dark);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'dark');
  });

  test('el tema del provider sigue a los ajustes', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(themeModeProvider), ThemeMode.system);

    await container
        .read(settingsProvider.notifier)
        .setThemeMode(ThemeMode.light);

    expect(container.read(themeModeProvider), ThemeMode.light);
  });

  test('los ajustes cambian el formato de dinero de la app', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(settingsProvider.notifier).save(
      const AppSettings(
        currencySymbol: '€',
        decimalDigits: 2,
        symbolAfter: true,
        themeMode: ThemeMode.system,
      ),
    );

    expect(Formatters.money(1234), '12,34 €');
  });
}
