# NOTAS — App "Gastos"

Registro de decisiones ambiguas y correcciones técnicas respecto de
`INSTRUCCIONES_APP_GASTOS.md`. Regla del documento: *"si algo es ambiguo, elige la
opción más simple y déjala anotada en NOTAS.md"*.

- **Paquete / app id:** `com.awachipipi.gastos`
- **Nombre visible:** `Gastos`
- **Plataforma objetivo:** solo Android (se eliminaron `ios/`, `linux/`, `macos/`, `web/`, `windows/`)
- **Última actualización:** Fase 1 completada

---

## 1. Correcciones al stack del documento (verificadas contra pub.dev, nov-2026)

| # | Documento | Reality check | Decisión |
|---|---|---|---|
| 1 | `sqlite3_flutter_libs` | El paquete está en **EOL** (`0.6.0+eol`): *"Not used anymore, update to version 3.x of package:sqlite3 instead"*. `drift_flutter` 0.3.1 ya depende de `sqlite3: ^3.0.0` | **Se elimina `sqlite3_flutter_libs`** del `pubspec`. Se declara `sqlite3: ^3.9.1` explícitamente. Sus binarios precompilados (Windows x64, Android arm64/x64…) llegan vía *hooks*, sin configuración extra |
| 2 | Flutter estable (implícito `compileSdk 36`) | `flutter_local_notifications` 23.0.1 **exige `compileSdk >= 37`** y *desugaring* de biblioteca core | `compileSdk = 37` fijo en `android/app/build.gradle.kts` + `isCoreLibraryDesugaringEnabled = true` + `coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")`. Se aplica **en Fase 1** para no romper el build en la Fase 7 |
| 3 | `colorValue => integer()(); // Color.value` | En Flutter 3.47, `Color.value` está **deprecado** (`deprecated_member_use`) | Se guarda `color.toARGB32()` y se reconstruye con `Color(colorValue)` |
| 4 | `flutter_riverpod` (implícito 2.x) | La actual es **Riverpod 3.5.0**, que rompe los patrones habituales: `StateProvider`/`StateNotifierProvider`/`ChangeNotifierProvider` deprecados, `FamilyNotifier` eliminado, subclases de `Ref` eliminadas, `AsyncValue.valueOrNull` eliminado, `Provider.autoDispose()` → `Provider(isAutoDispose: true)` | Solo se usan **`Notifier` / `AsyncNotifier` / `StreamProvider` / `Provider`**. No se copian ejemplos de Riverpod 2 |
| 5 | Sin `flutter_localizations` | Sin él los *date pickers* no se traducen; además `intl` lanza *"Locale data has not been initialized"* para `es` | Se añade `flutter_localizations` (sdk) + `GlobalMaterialLocalizations/Widgets/Cupertino` + `initializeDateFormatting('es')` en `main()` |
| 6 | `drift` y `drift_dev` sueltos | Hoy `drift 2.35.4` vs `drift_dev 2.35.3` | Se **fijan ambos en `2.35.3`** para que no haya desfase entre runtime y generador |
| 7 | `share_plus` | v13 exige `SharePlus.instance.share(ShareParams(...))`; `Share.shareXFiles` está obsoleto | Se usará la API `ShareParams` desde el principio |
| 8 | `go_router` | v18.1.4 (Flutter ≥ 3.44 ✔) | Las 4 pestañas se implementan con **`StatefulShellRoute.indexedStack`** para preservar el estado de cada pestaña |

Versiones fijadas: `drift 2.35.3`, `drift_flutter 0.3.1`, `sqlite3 3.9.1`,
`flutter_riverpod 3.5.0`, `go_router 18.1.4`, `fl_chart 1.3.1`,
`flutter_local_notifications 23.0.1`, `intl 0.20.3`, `shared_preferences 2.5.6`,
`csv 8.0.0`, `share_plus 13.3.1`, `path_provider 2.1.6`, `build_runner 2.17.1`.

---

## 2. Decisiones sobre el modelo de datos

| Tema | Decisión |
|---|---|
| **"Otros" duplicado** | Existe un "Otros" de gasto y otro de ingreso. Al borrar una categoría, los movimientos se reasignan al **"Otros" del mismo tipo**. El "Otros" se identifica por `(name, type, isDefault)`, **nunca por id fijo** |
| **Unicidad de categorías** | `UNIQUE(name, type)`. Se muestra error amigable al crear una categoría repetida |
| **Claves foráneas** | Drift **no activa los FKs por defecto**: se ejecuta `PRAGMA foreign_keys = ON` en `beforeOpen` |
| **Borrado de categoría** | En una única transacción: (1) reasignar movimientos al "Otros" del mismo tipo, (2) borrar los presupuestos de esa categoría, (3) borrar la categoría |
| **Fechas** | Se guardan **normalizadas a medianoche local** (día sin hora). Los consultas por mes usan el rango `[inicio de mes, inicio del mes siguiente)` para evitar errores de fin de mes (31/12 → 31/01) |
| **Fecha máxima** | `hoy + 365 días` ("no permitir fechas futuras más de 1 año") |
| **Búsqueda por nota** | `LIKE '%texto%'` con `COLLATE NOCASE` (el `LIKE` de SQLite solo ignora mayúsculas ASCII) |
| **Presupuestos** | Solo para categorías de **gasto** (el modelo permite budgets de ingreso → se restringe en el repositorio). `limitCents > 0` |
| **Alertas 80 % / 100 %** | Se añaden dos columnas a `Budgets`: `alerted80` y `alerted100`. Al cruzar un umbral se marcan y **se rearman** si el gasto total de la categoría baja por debajo del umbral (p. ej. al borrar el movimiento que lo disparó) |

---

## 3. Decisiones de comportamiento

| Tema | Decisión |
|---|---|
| **Parseo de monto** | Se acepta `.` **o** `,` como separador decimal. **No** se permiten separadores de miles. Máximo 2 decimales. La conversión a centavos es **aritmética entera** (`parteEntera * 100 + decimales`), nunca `double` → `round()` |
| **Umbrales** | Barras de presupuesto: verde < 70 %, amarillo 70-99 %, rojo ≥ 100 %. Notificaciones: 80 % (aviso) y 100 % (exceso). La diferencia es intencional: el aviso temprano es una alerta, el color communicates el estado actual |
| **Alerta en la pantalla de alta** | §7.2 = **SnackBar/dialog dentro de la app**. §7.5 = **notificación del sistema**. Ambos consultan el mismo servicio de presupuestos |
| **Permiso de notificaciones** | Se pide **tras interacción del usuario** (al crear el primer presupuesto), no al arrancar la app: Android 13+ deniega el permiso si se solicita fuera de una interacción y el plugin lo documenta explícitamente |
| **Deshacer borrado** | El movimiento eliminado se **conserva en memoria** y se reinserta al pulsar "Deshacer" (el `id` cambia; se acepta y se anota). No se implementa borrado lógico |
| **Edición de movimiento** | Si se cambia de Gasto a Ingreso, la categoría se ajusta al nuevo tipo (se selecciona la primera categoría válida del tipo). Si se cambia la fecha a otro mes, el presupuesto del **nuevo** mes es el que se evalúa |
| **Export CSV** | Exporta **todo** el histórico. Separador `;` y **UTF-8 con BOM** (Excel en es-ES usa `;` y rompe acentos con UTF-8 sin BOM) |
| **Moneda** | Ajustes: `symbol` (texto libre), `decimalDigits` (2), posición del símbolo (antes/después), locale `es`. El formateo usa `NumberFormat` + símbolo manual (no `NumberFormat.currency`, que ata a códigos ISO) |
| **Borrar todos los datos** | Borra movimientos y presupuestos, **restaura las categorías por defecto** y **conserva los ajustes** (moneda/tema) |
| **Barra de balance** | Verde si > 0, rojo si < 0, neutro (scheme.onSurface) si = 0 |
| **"Últimos 5 movimientos"** | Del **mes seleccionado** en Inicio, ordenados por fecha descendente |
| **Gráfico de 6 meses** | Incluye el mes actual y los 5 anteriores; los meses sin datos muestran 0 |
| **Pruebas** | "Totales, porcentajes y moneda" se prueban como **funciones puras** en `core/` (`MoneyFormatter`, `BudgetProgress`, `MonthTotals`), sin base de datos. Los repositorios se prueban con `NativeDatabase.memory()` |

---

## 4. Estructura

- `lib/core/router.dart` contiene también el `AppShell` (barra inferior) para no
  desviar la estructura de carpetas definida en §5 del documento.
- `lib/core/formatters.dart` y `lib/core/constants.dart` se crean en Fase 1
  (figuran en §5 del documento) aunque solo se usen a partir de las fases 2, 4 y 8.
- El menú superior de Inicio (Categorías / Ajustes) se añade en la **Fase 5**, cuando
  exista la pantalla de Categorías; en Fase 1 solo existen las 4 pestañas.

---

## 5. Estado de las fases

| Fase | Estado | Notas |
|---|---|---|
| 1 | ✅ Completada | `ProviderScope`, `go_router` con `StatefulShellRoute.indexedStack`, temas claro/oscuro, 4 pestañas vacías navegables, `compileSdk 37` + desugaring configurados |
| 2 | ⏳ Pendiente | Tablas drift, migración, repositorios, providers, tests en memoria |
| 3 | ⏳ Pendiente | — |
| 4 | ⏳ Pendiente | — |
| 5 | ⏳ Pendiente | — |
| 6 | ⏳ Pendiente | — |
| 7 | ⏳ Pendiente | — |
| 8 | ⏳ Pendiente | — |
