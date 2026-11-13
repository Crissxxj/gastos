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

  runApp(const ProviderScope(child: GastosApp()));
}
