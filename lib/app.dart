import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'providers/database_provider.dart';
import 'providers/settings_provider.dart';

class GastosApp extends ConsumerStatefulWidget {
  const GastosApp({super.key});

  @override
  ConsumerState<GastosApp> createState() => _GastosAppState();
}

class _GastosAppState extends ConsumerState<GastosApp> {
  @override
  void initState() {
    super.initState();

    // Abre la base de datos: en el primer arranque crea el esquema y las 12
    // categorías por defecto (§6, criterio de aceptación de la Fase 2).
    unawaited(
      ref.read(databaseInitializationProvider.future).catchError((
        Object error,
        StackTrace stackTrace,
      ) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'gastos',
            context: ErrorDescription('al inicializar la base de datos'),
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      locale: const Locale(AppConstants.locale),
      supportedLocales: const [Locale(AppConstants.locale)],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
