# Gastos

App **Android** (Flutter) para registrar ingresos y gastos, ver estadísticas y
controlar presupuestos mensuales. Funciona **100 % offline**: todos los datos se
guardan en el teléfono.

- **Paquete / app id:** `com.awachipipi.gastos`
- **Locale:** español (`es`)
- **Estado:** Fase 8 completada + pendientes técnicos (CSV con presupuestos, icono adaptativo y APK release firmado) — app terminada

## Documentación del proyecto

| Archivo | Contenido |
|---|---|
| `INSTRUCCIONES_APP_GASTOS.md` | Especificación funcional original (fases, modelo de datos, pantallas) |
| `NOTAS.md` | Decisiones tomadas sobre ambigüedades, correcciones al stack y estado de las fases |

## Stack

| Necesidad | Paquete |
|---|---|
| Framework | Flutter 3.47.x / Dart 3.13.x |
| Base de datos local | `drift` 2.35.3, `drift_flutter` 0.3.1, `sqlite3` 3.9.1 |
| Estado | `flutter_riverpod` 3.5.0 |
| Navegación | `go_router` 18.1.4 |
| Gráficos | `fl_chart` 1.3.1 |
| Notificaciones | `flutter_local_notifications` 23.0.1 |
| Fechas y moneda | `intl` 0.20.3 |
| Preferencias | `shared_preferences` 2.5.6 |
| Exportar/compartir | `csv` 8.0.0, `share_plus` 13.3.1, `path_provider` 2.1.6 |
| Generación de código | `build_runner` 2.17.1, `drift_dev` 2.35.3 |

## Comandos

```bash
flutter pub get
flutter analyze
flutter test

# Regenerar el código de drift (tras cambiar las tablas)
dart run build_runner build

# APK de release
flutter build apk --release
# -> build/app/outputs/flutter-apk/app-release.apk
```

## Notas de Android

- `compileSdk = 37` es obligatorio: `flutter_local_notifications` 23+ lo exige.
- El *desugaring* de biblioteca core está habilitado (`desugar_jdk_libs:2.1.4`).
- **Firma de release:** `android/keystore/gastos-release.keystore` (alias `gastos`,
  contraseñas en `android/key.properties`, no versionados). Si `key.properties`
  no existe, el build de release cae a la firma de debug. Ver NOTAS.md §10b.
- **Icono adaptativo** (Android 8+): `mipmap-anydpi-v26/` con background de color
  y foreground PNG; los `ic_launcher.png` previos cubren Android < 8.
- El CSV exportado incluye los movimientos **y los presupuestos** (filas con
  tipo `Presupuesto`, mes `MM/yyyy`).
