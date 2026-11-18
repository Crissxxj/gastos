import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../core/formatters.dart';

/// Ajustes de la app (§7.7).
class AppSettings {
  const AppSettings({
    this.currencySymbol = AppConstants.defaultCurrencySymbol,
    this.decimalDigits = 2,
    this.symbolAfter = false,
    this.themeMode = ThemeMode.system,
    this.appLockEnabled = false,
  });

  /// Símbolo de la moneda (texto libre).
  final String currencySymbol;

  /// Decimales del importe (0, 1 o 2).
  final int decimalDigits;

  /// Si el símbolo va detrás del importe en lugar de delante.
  final bool symbolAfter;

  /// Tema de la app: claro, oscuro o el del sistema.
  final ThemeMode themeMode;

  /// Pedir huella/PIN del teléfono al abrir la app (Fase 9).
  final bool appLockEnabled;

  AppSettings copyWith({
    String? currencySymbol,
    int? decimalDigits,
    bool? symbolAfter,
    ThemeMode? themeMode,
    bool? appLockEnabled,
  }) => AppSettings(
    currencySymbol: currencySymbol ?? this.currencySymbol,
    decimalDigits: decimalDigits ?? this.decimalDigits,
    symbolAfter: symbolAfter ?? this.symbolAfter,
    themeMode: themeMode ?? this.themeMode,
    appLockEnabled: appLockEnabled ?? this.appLockEnabled,
  );

  /// Lee los ajustes de las preferencias.
  static AppSettings fromPreferences(SharedPreferences prefs) {
    return AppSettings(
      currencySymbol:
          prefs.getString(_keySymbol) ?? AppConstants.defaultCurrencySymbol,
      decimalDigits: prefs.getInt(_keyDecimals) ?? 2,
      symbolAfter: prefs.getBool(_keySymbolAfter) ?? false,
      themeMode: _themeModeFromName(prefs.getString(_keyThemeMode)),
      appLockEnabled: prefs.getBool(_keyAppLock) ?? false,
    );
  }

  /// Guarda los ajustes en las preferencias.
  Future<void> saveTo(SharedPreferences prefs) async {
    await prefs.setString(_keySymbol, currencySymbol);
    await prefs.setInt(_keyDecimals, decimalDigits);
    await prefs.setBool(_keySymbolAfter, symbolAfter);
    await prefs.setString(_keyThemeMode, themeMode.name);
    await prefs.setBool(_keyAppLock, appLockEnabled);
  }

  static const String _keySymbol = 'currency_symbol';
  static const String _keyDecimals = 'currency_decimals';
  static const String _keySymbolAfter = 'currency_symbol_after';
  static const String _keyThemeMode = 'theme_mode';
  static const String _keyAppLock = 'app_lock_enabled';

  static ThemeMode _themeModeFromName(String? name) {
    return switch (name) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }
}

/// Ajustes de la app, persistidos con `shared_preferences`.
///
/// Mientras se cargan se usan los valores por defecto; en cuanto llegan, la
/// pantalla se actualiza sola.
class SettingsController extends Notifier<AppSettings> {
  /// Marca que el usuario ya cambió algo: la carga inicial no debe pisar sus
  /// cambios.
  bool _changedByUser = false;

  @override
  AppSettings build() {
    unawaited(_load());
    return const AppSettings();
  }

  /// Carga los ajustes guardados.
  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();

    // El provider puede haber desaparecido mientras se cargaba.
    if (!ref.mounted) return;

    final settings = AppSettings.fromPreferences(prefs);

    // Si el usuario ya cambió algo, sus cambios mandan.
    if (_changedByUser) return;

    state = settings;
    _applyToFormatters(settings);
  }

  /// Guarda unos ajustes nuevos y los aplica al formato de moneda.
  Future<void> save(AppSettings settings) async {
    _changedByUser = true;
    state = settings;
    _applyToFormatters(settings);

    final prefs = await SharedPreferences.getInstance();
    await settings.saveTo(prefs);
  }

  /// Cambia solo el tema.
  Future<void> setThemeMode(ThemeMode mode) async {
    final current = state;
    await save(current.copyWith(themeMode: mode));
  }

  /// Cambia el bloqueo con huella/PIN (Fase 9).
  Future<void> setAppLockEnabled(bool enabled) async {
    final current = state;
    await save(current.copyWith(appLockEnabled: enabled));
  }

  /// Aplica el formato de moneda a los formateadores.
  static void _applyToFormatters(AppSettings settings) {
    Formatters.configureCurrency(
      symbol: settings.currencySymbol,
      decimals: settings.decimalDigits,
      symbolAfter: settings.symbolAfter,
    );
  }
}

final settingsProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

/// Tema de la app: el configurado en Ajustes.
final themeModeProvider = Provider<ThemeMode>((ref) {
  return ref.watch(settingsProvider).themeMode;
});
