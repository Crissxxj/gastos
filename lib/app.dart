import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'providers/auth_providers.dart';
import 'providers/lock_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/login/lock_screen.dart';

class GastosApp extends ConsumerStatefulWidget {
  const GastosApp({super.key});

  @override
  ConsumerState<GastosApp> createState() => _GastosAppState();
}

class _GastosAppState extends ConsumerState<GastosApp> {
  StreamSubscription<dynamic>? _bootstrapSubscription;
  final Set<String> _bootstrappedUsers = {};

  @override
  void initState() {
    super.initState();

    // Primera sesión del usuario: si es su primer login, siembra las 12
    // categorías por defecto (§6) y crea su documento `users/{uid}`.
    _bootstrapSubscription = ref
        .read(authServiceProvider)
        .authStateChanges
        .listen((user) async {
          if (user == null || _bootstrappedUsers.contains(user.uid)) return;
          _bootstrappedUsers.add(user.uid);
          try {
            await ref.read(bootstrapServiceProvider).ensureReady(user.uid);
          } catch (error, stackTrace) {
            FlutterError.reportError(
              FlutterErrorDetails(
                exception: error,
                stack: stackTrace,
                library: 'gastos',
                context: ErrorDescription('al preparar la cuenta del usuario'),
              ),
            );
          }
        });
  }

  @override
  void dispose() {
    _bootstrapSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locked = ref.watch(lockedProvider);

    if (locked) {
      // Pantalla de bloqueo: la app no muestra nada hasta pasar la huella o
      // el PIN del teléfono (Fase 9).
      return MaterialApp(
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
        home: const LockScreen(),
      );
    }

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
