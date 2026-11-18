import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/constants.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Los símbolos de fecha de `intl` para el locale `es` deben inicializarse
  // explícitamente (ver NOTAS.md §1.5).
  await initializeDateFormatting(AppConstants.locale);

  // Firebase: en Android el plugin de Gradle inyecta la configuración desde
  // android/app/google-services.json (Fase 9).
  await Firebase.initializeApp();

  // Caché en disco de Firestore (Fase 11): la app abre al instante con los
  // datos descargados y sigue funcionando sin internet; cuando vuelve la
  // red, se sincroniza sola.
  try {
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
  } catch (_) {
    // Si el dispositivo no admite caché persistente, la app sigue con la
    // caché en memoria: no es motivo para bloquear el arranque.
  }

  runApp(const ProviderScope(child: GastosApp()));
}
