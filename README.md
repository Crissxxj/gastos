# Gastos

App **Android** (Flutter) para registrar ingresos y gastos, ver estadísticas,
controlar presupuestos mensuales y llevar el control de **deudas**, con
**cuenta propia en la nube** (Firebase Auth + Firestore) y bloqueo con
huella/PIN.

- **Paquete / app id:** `com.awachipipi.gastos`
- **Locale:** español (`es`)
- **Estado:** Fase 11 completada — app en la nube con login (Google / correo),
  datos privados por cuenta, deudas, bloqueo biométrico, carga con esqueletos
  (sin rueditas infinitas) y uso sin conexión

## Documentación del proyecto

| Archivo | Contenido |
|---|---|
| `INSTRUCCIONES_APP_GASTOS.md` | Especificación funcional original (fases, modelo de datos, pantallas) |
| `NOTAS.md` | Decisiones tomadas sobre ambigüedades, correcciones al stack, migración a Firebase (§13), mejoras (§14) y carga sin bloqueos + revisión visual (§15) |

## Stack

| Necesidad | Paquete |
|---|---|
| Framework | Flutter 3.47.x / Dart 3.13.x |
| Nube | `firebase_core` 4.15.2, `firebase_auth` 6.7.1, `cloud_firestore` 6.10.2 |
| Login | `google_sign_in` 7.2.0 (Google) + correo/contraseña de Firebase Auth |
| Bloqueo | `local_auth` 2.3.0 (huella / rostro / PIN) |
| Estado | `flutter_riverpod` 3.5.0 |
| Navegación | `go_router` 18.1.4 |
| Gráficos | `fl_chart` 1.3.1 |
| Notificaciones | `flutter_local_notifications` 23.0.1 |
| Fechas y moneda | `intl` 0.20.3 |
| Preferencias | `shared_preferences` 2.5.6 |
| Exportar/compartir | `csv` 8.0.0, `share_plus` 13.3.1, `path_provider` 2.1.6 |

## Datos y privacidad

- Cada usuario solo puede leer y escribir sus propios datos:
  `users/{uid}/transactions|categories|budgets|debts`.
- Las reglas de seguridad están en `firestore.rules` (hay que pegarlas en la
  consola de Firebase → Firestore → Reglas).
- La app funciona sin conexión: Firestore guarda una caché local y sincroniza
  al volver el internet.
- Las contraseñas las gestiona Firebase Auth; la app nunca las almacena.
- **Eliminar cuenta:** Ajustes → Cuenta → Eliminar cuenta borra la cuenta y
  todos sus datos (movimientos, categorías, presupuestos y deudas). Requisito
  de Play Store.
- **Páginas web para Play:** ya publicadas en GitHub Pages:
  - https://crissxxj.github.io/gastos-legal/privacidad.html
  - https://crissxxj.github.io/gastos-legal/eliminar-cuenta.html
  (código fuente en el repo público `Crissxxj/gastos-legal` y en `docs/`).
- **En la app:** Ajustes → Acerca de → Política de privacidad abre la página.

## Comandos

```bash
flutter pub get
flutter analyze
flutter test

# APK de release
flutter build apk --release
# -> build/app/outputs/flutter-apk/app-release.apk
```

## Notas de Android

- `compileSdk = 37` es obligatorio: `flutter_local_notifications` 23+ lo exige.
- El *desugaring* de biblioteca core está habilitado (`desugar_jdk_libs:2.1.4`).
- **Firma de release:** `android/keystore/gastos-release.keystore` (alias `gastos`,
  contraseñas en `android/key.properties`, no versionados). Si `key.properties`
  no existe, el build de release cae a la firma de debug.
- **Icono adaptativo** (Android 8+): `mipmap-anydpi-v26/` con background de color
  y foreground PNG generado desde `icono_app.png`; los `ic_launcher.png`
  previos cubren Android < 8.
- **Google Sign-In:** las huellas SHA-1 de release y debug están registradas en
  el proyecto de Firebase (`gastos-4ec22`).
- El CSV exportado incluye los movimientos **y los presupuestos** (filas con
  tipo `Presupuesto`, mes `MM/yyyy`).
