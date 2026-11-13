import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Modo del tema de la app (§7.7).
///
/// En la Fase 1 solo se usa `ThemeMode.system`; la persistencia con
/// `shared_preferences` y el selector claro/oscuro/sistema llegan en la Fase 8.
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.system;
}

final themeModeProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);
