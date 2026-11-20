# NOTAS — App "Gastos"

Registro de decisiones ambiguas y correcciones técnicas respecto de
`INSTRUCCIONES_APP_GASTOS.md`. Regla del documento: *"si algo es ambiguo, elige la
opción más simple y déjala anotada en NOTAS.md"*.

- **Paquete / app id:** `com.awachipipi.gastos`
- **Nombre visible:** `Gastos`
- **Plataforma objetivo:** solo Android (se eliminaron `ios/`, `linux/`, `macos/`, `web/`, `windows/`)
- **Última actualización:** Fase 4 completada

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

## 3. Hallazgos técnicos de la Fase 2 (Flutter 3.47 + drift 2.35.3)

| Tema | Detalle | Decisión |
|---|---|---|
| **`IconData` ya no se puede construir en runtime** | Flutter 3.47 marcó `codePoint`, `fontFamily` y `fontPackage` de `IconData` con `@mustBeConst`. Además, crear instancias no constantes rompe el *icon tree-shaking* en release | El esquema **mantiene `iconCode` (codePoint)** tal como pide el documento, pero el codePoint se resuelve contra una tabla `const` del set fijo (`CategoryVisuals.iconFromCode`). Todos los `IconData` siguen siendo constantes y el release funciona |
| **`material.dart` choca con drift** | `Table` y `Column` existen en ambos paquetes; `isNull`/`isNotNull` chocan entre drift y `package:matcher` | `import 'package:flutter/material.dart' hide Column, Table;` en `lib/data/database.dart` y sin importar drift en el test que usa los matchers |
| **drift renombra las columnas a snake_case** | `amountCents` → `amount_cents` en el SQL real | El SQL crudo de `getLastMonthsTotals` usa `amount_cents`. El resto de consultas usa el DSL de drift, inmune al cambio |
| **`DateTime` se guarda como unix epoch en segundos** | Drift almacena `millisecondsSinceEpoch ~/ 1000`; el `strftime` de SQLite interpretaría ese entero como día juliano | Para agrupar por mes: `strftime('%Y-%m', datetime(date, 'unixepoch', 'localtime'))`. El modificador `localtime` evita que el mes se desplace en husos horarios al este de UTC |
| **Claves foráneas desactivadas por defecto** | SQLite ignora los FKs salvo `PRAGMA foreign_keys = ON` | Se activa en `beforeOpen` y `transactions.categoryId` usa `onDelete: restrict` (la reasignación a "Otros" se hace explícitamente en el repositorio) |
| **`sum(filter:)`** | Permite calcular ingresos y gastos en una sola consulta | `watchMonthTotals` usa dos agregados con filtro sobre la misma consulta, en tiempo real |
| **`readNullable` no existe en `TypedResult`** | En drift 2.35 `TypedResult.read()` ya devuelve `D?` | Se usa `row.read(expr) ?? 0` |

### Esquema final

- `Categories`: `UNIQUE(name, type)` y `CHECK (type IN ('expense','income'))`
- `Transactions`: `CHECK (type IN ('expense','income'))`, FK a `Categories` con `RESTRICT`
- `Budgets`: `UNIQUE(category_id, year, month)`, FK a `Categories` con `CASCADE`,
  más `alerted80` y `alerted100` para no repetir notificaciones
- Archivo de base de datos: `gastos.sqlite` en `getApplicationSupportDirectory()`

---

## 4. Decisiones de comportamiento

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

## 5. Hallazgos técnicos y decisiones de la Fase 3 (movimientos e historial)

### Hallazgos técnicos

| Tema | Detalle | Decisión |
|---|---|---|
| **`intl` exige `initializeDateFormatting`** | `Formatters.day/month/shortDay/shortDate` lanzaban *"Locale data has not been initialized"* en cualquier test que no pase por `main()` | `initializeDateFormatting` registra los datos de **todos** los locales de forma **síncrona** (solo devuelve un Future ya completado), así que `Formatters` la invoca de forma **perezosa e idempotente** (`_ensureDateSymbols`). `main()` también la llama, pero la app ya no depende de que se haya ejecutado |
| **drift usa timers internos** | Al cancelar un stream provider, drift agenda un `Timer.run` (reloj **fake**) y `Database.close()` espera a esos timers pendientes | En los tests de widget el orden es: desenfocar (cursor parpadeante) → `pumpWidget(SizedBox.shrink())` → `pump(1 ms)` para **drenar el reloj fake** → `tester.runAsync(db.close)`. Sin el `pump` con duración, `close()` queda esperando y el test expira a los 10 minutos |
| **`pump()` sin duración no avanza el reloj** | En `flutter_test`, `pump()` sin argumento no hace `elapse`, de modo que un `Timer.run` (duración 0) nunca se dispara | Todos los `pump` que deben drenar timers llevan una duración explícita |
| **`AsyncValue.valueOrNull` no existe en Riverpod 3** | El accessor se eliminó en la v3 | Se usa `AsyncValue.value` (y `value ?? []` cuando hace falta tolerar el estado de carga) |
| **El botón "Guardar" no cabía en la ventana de test** | La ventana por defecto de `testWidgets` es 800×600 y el `ListView` del formulario no lo muestra | Los tests fijan `tester.view.physicalSize = Size(500, 1400)` y restauran el valor en el `tearDown` |
| **La pantalla de alta debe poder abrirse sin router** | Los tests la montan con un `Navigator` propio, y `context.pop()` de `go_router` exige un `GoRouter` en el árbol | La pantalla usa `Navigator.of(context).pop()`; con `go_router` el resultado es el mismo |
| **`Dismissible` en una lista que se refresca sola** | Si `confirmDismiss` devuelve `true`, el widget entra en estado "descartado" y Flutter lanza *"A dismissed Dismissible widget is still part of the tree"* cuando la lista tarda más de `resizeDuration` (300 ms) en quitar la fila | El borrado se hace dentro de `confirmDismiss` y el `Dismissible` usa **`resizeDuration: null`**: la fila nunca entra en el estado descartado y desaparece cuando el stream de drift actualiza la lista |

### Decisiones de la Fase 3

| Tema | Decisión |
|---|---|
| **Punto de entrada de "crear"** | El **FAB de Inicio** se añade en esta fase aunque §7.1 lo sitúe en Inicio: sin él no hay forma de llegar al formulario desde el punto de entrada natural |
| **Rutas de alta/edición** | `/movimiento/nuevo` y `/movimiento/:id` cuelgan **fuera del shell** de pestañas, para que el formulario no muestre la barra inferior |
| **Mes seleccionado compartido** | `selectedMonthProvider` es el mismo para Inicio y Historial: el selector de mes de §7.3 cambia el mes de toda la app, no solo de una pantalla |
| **Deshacer el borrado** | El movimiento se conserva en memoria y se reinserta (cambia el `id`). Se muestra un `SnackBar` con la acción "Deshacer" (§7.3) |
| **Edición desde el historial** | Un toque sobre la fila abre `/movimiento/:id`; el `Dismissible` (deslizar a la izquierda) borra |
| **Lógica de alertas** | `BudgetAlertChecker` (en `providers/budget_providers.dart`) decide el nivel 80 %/100 %; la pantalla solo muestra el `SnackBar` (§7.2) |

---

## 6. Hallazgos técnicos y decisiones de la Fase 4 (Inicio)

### Hallazgos técnicos

| Tema | Detalle | Decisión |
|---|---|---|
| **`pumpAndSettle` se cuelga con los indicadores de progreso** | El `CircularProgressIndicator` anima de forma indefinida, así que `pumpAndSettle` nunca converge: el smoke test agotó el timeout de 10 minutos | En los tests de widget se usan **pumps acotados** (`pump()` + `pump(50 ms)` repetidos) en lugar de `pumpAndSettle` |
| **La tarjeta de resumen tiene que ser testeable aislada** | §9 pide "pruebas de widget ... tarjeta de resumen" | `SummaryCard` es un widget **puro**: recibe `incomeCents`/`expenseCents` ya calculados y no conoce la base de datos. Los totales los aporta `monthTotalsProvider` |
| **Consultar solo 5 movimientos** | El provider del mes ya devuelve el mes completo ordenado por fecha descendente | Se toman los 5 primeros (`HomeScreen.recentLimit = 5`). No hace falta una consulta nueva con `LIMIT` para una app personal |
| **Estado de carga del resumen** | Al abrir la app el stream todavía no ha emitido | La tarjeta se sustituye por un indicador de progreso; si el stream falla, se muestran los totales a cero en lugar de una pantalla en blanco |
| **Los importes se repiten en la tarjeta y en las fichas** | El balance `-$12,34` aparece también en la ficha del movimiento, y sin gastos el ingreso y el balance coinciden | En los tests las aserciones se acotan con `find.descendant(of: find.byKey(Key('summary-card')), ...)` |

### Decisiones de la Fase 4

| Tema | Decisión |
|---|---|
| **Toque en un movimiento de Inicio** | Abre la **edición** (`/movimiento/:id`), igual que en el Historial |
| **Selector de mes compartido** | Inicio y Historial usan el mismo `selectedMonthProvider`, así que el mes elegido se ve en las dos pantallas |
| **Color del balance** | Verde si es positivo, rojo si es negativo y neutro (`onSurface`) si es cero (NOTAS.md §4) |
| **Sin agrupado por día** | Los últimos 5 movimientos se listan planos: el agrupado por día es propio del Historial (§7.3) |
| **Sin botón "ver todo"** | §7.1 no lo pide; el Historial está a un toque en la barra inferior |

---

## 7. Hallazgos técnicos y decisiones de la Fase 5 (Categorías)

### Hallazgos técnicos

| Tema | Detalle | Decisión |
|---|---|---|
| **La categoría "Otros" tiene que ser de solo lectura** | Si se renombra, `findOther` deja de encontrarla: al borrar otra categoría sus movimientos quedarían con una clave foránea inexistente y el borrado fallaría con un error poco claro | En la interfaz "Otros" no se puede renombrar, cambiar icono/color ni eliminar: el campo va `readOnly` y los selectores van dentro de un `IgnorePointer` |
| **El icono y el color se guardan como `codePoint` y ARGB** | Flutter 3.47 no permite construir `IconData` en runtime (NOTAS.md §3) | Los selectores trabajan con el `codePoint` del set fijo y con el valor ARGB de la paleta |
| **`Category` no choca con `material.dart`** | A diferencia de `Table` y `Column` (NOTAS.md §3), `material.dart` **no** exporta ningún `Category` | No hace falta `hide Category`; la fila de drift se usa sin ambigüedad |
| **Los chips de categoría del formulario se actualizan solos** | `categoriesByTypeProvider` es un `StreamProvider` | La categoría nueva aparece en el formulario sin recargar nada |

### Decisiones de la Fase 5

| Tema | Decisión |
|---|---|
| **Lista separada por tipo** | Dos pestañas (**Gastos** / **Ingresos**) en lugar de una lista con encabezados: al crear desde una pestaña, el tipo ya está decidido |
| **El tipo viaja en la ruta** | `/categoria/nuevo?tipo=expense` (y `/categoria/:id` para editar) |
| **Eliminar desde el formulario** | Botón "Eliminar categoría" con diálogo de confirmación. **No** es swipe: el borrado reasigna movimientos y borra presupuestos, así que es irreversible |
| **Menú en Inicio** | `PopupMenuButton` con "Categorías" (la entrada "Ajustes" llega en la Fase 8) |
| **Rutas fuera del shell** | `/categorias`, `/categoria/nuevo` y `/categoria/:id` cuelgan fuera de las pestañas, sin barra inferior, igual que las de movimientos |
| **Las categorías por defecto se distinguen** | Las que trae la app muestran el subtítulo "Categoría por defecto" y un candado las de tipo "Otros" |

---

## 8. Hallazgos técnicos y decisiones de la Fase 6 (Estadísticas)

### Hallazgos técnicos

| Tema | Detalle | Decisión |
|---|---|---|
| **Los providers de estadísticas cacheaban los datos** | Eran `FutureProvider`: al añadir un movimiento, la pantalla de Estadísticas seguía mostrando los valores viejo (la pestaña vive en el `IndexedStack` del shell) | Se añaden `watchSpendingByCategory` y `watchLastMonthsTotals` al repositorio y los providers pasan a `StreamProvider`: los gráficos se refrescan solos al añadir o borrar un movimiento |
| **Los porcentajes redondeados no sumaban 100** | Redondeando cada parte por separado, tres categorías iguales daban 33 + 33 + 33 = 99 | `StatsSummary.categoryShares` corrige la diferencia **de una en una**, empezando por la categoría más grande: la suma siempre es exactamente 100 |
| **Unidades del gráfico de barras** | Con los importes en centavos, el eje marcaba miles de unidades | Los gráficos trabajan en **unidades** (centavos ÷ 100), de modo que el eje se lee en cientos o miles |
| **Eje vertical del gráfico de barras** | Con el símbolo de moneda las etiquetas no caben | El eje muestra el número sin símbolo ni decimales; la leyenda (Ingresos / Gastos) explica cada color |
| **API de `fl_chart` 1.3.1** | `PieChartData`/`PieChartSectionData` y `BarChartData`/`BarChartGroupData`/`BarChartRodData`, con `AxisTitles`/`SideTitles` | Se comprobó la API en el paquete instalado antes de escribir los widgets |

### Decisiones de la Fase 6

| Tema | Decisión |
|---|---|
| **Mismo mes que Inicio e Historial** | El selector usa el `selectedMonthProvider` compartido; el gráfico de barras muestra los 6 meses que terminan en ese mes |
| **Leyenda con importe y porcentaje** | Cada fila lleva color, nombre, importe y porcentaje; debajo, el total del mes |
| **Categoría con más gasto** | Una tarjeta con el texto: *"En noviembre 2026 gastaste más en Transporte: $99,99 (66 % del total)."* |
| **Solo gastos en el gráfico circular** | Los ingresos no son un gasto: aparecen únicamente en el gráfico de barras |
| **Sin datos** | Si el mes no tiene gastos, la tarjeta lo dice en vez de mostrar un círculo vacío |

---

## 9. Hallazgos técnicos y decisiones de la Fase 7 (Presupuestos)

### Hallazgos técnicos

| Tema | Detalle | Decisión |
|---|---|---|
| **La API de `flutter_local_notifications` 23 usa parámetros con nombre** | `initialize({required InitializationSettings settings})` y `show({required int id, ...})` | Se comprobó la API en el paquete instalado antes de escribir el servicio |
| **El permiso de notificaciones se pide en runtime** | Android 13+ no concede `POST_NOTIFICATIONS` al instalar la app | Se declara en el manifiesto y se pide con `requestNotificationsPermission()` **tras una interacción del usuario** (al guardar el primer límite) y solo una vez por sesión |
| **El plugin no se puede construir en un test** | `FlutterLocalNotificationsPlugin()` busca la plataforma al crearse | `NotificationService` resuelve el plugin **de forma perezosa** y sus métodos son sobrescribibles: los tests usan un doble que registra las alertas |
| **El aviso dentro de la app y la notificación eran la misma lógica** | Duplicarla hacía que se avisara dos veces o que una se perdiera | `BudgetAlertService` es la **única fuente**: devuelve la alerta para la SnackBar (§7.2) y envía la notificación (§7.5) |
| **Los umbrales ya notificados se guardan en la base** | Las columnas `alerted80` y `alerted100` evitan repetir el aviso | Al bajar el gasto por debajo del nivel, el servicio **rearma** el umbral: al borrar el movimiento que lo disparó se puede volver a avisar |

### Decisiones de la Fase 7

| Tema | Decisión |
|---|---|
| **Lista de todas las categorías de gasto** | Las que no tienen límite muestran "Sin límite"; el límite se pone tocando la categoría |
| **Colores de la barra** | Verde < 70 %, amarillo 70-99 %, rojo ≥ 100 % (NOTAS.md §4) |
| **El aviso dentro de la app se mantiene** | La SnackBar aparece al guardar un gasto que deja la categoría sobre el 80 %; la notificación del sistema es adicional |
| **Un presupuesto por categoría y mes** | La tabla tiene `UNIQUE(category_id, year, month)`: cambiar el límite actualiza el existente |
| **Identificador estable en las notificaciones** | `id = presupuesto.id * 2` para el 80 % y `id = presupuesto.id * 2 + 1` para el 100 %, para que una notificación sustituya a la anterior |

---

## 10. Hallazgos técnicos y decisiones de la Fase 8 (Ajustes y cierre)

### Hallazgos técnicos

| Tema | Detalle | Decisión |
|---|---|---|
| **`AsyncNotifier` tenía una carrera entre la carga y el guardado** | Guardar los ajustes y cargar las preferencias a la vez hacía que la carga inicial pisara los cambios recién guardados (el test lo detectó) | `SettingsController` es un `Notifier` síncrono: arranca con los valores por defecto, carga las preferencias en segundo plano y **un flag `_changedByUser`** hace que los cambios del usuario ganen a la carga inicial |
| **`RadioListTile` ya no lleva `groupValue`/`onChanged`** | Flutter 3.47 los agrupa en el widget nuevo `RadioGroup<T>` | Los radios del tema van dentro de un `RadioGroup<ThemeMode>` |
| **El `update` de Riverpod está reservado** | Sobrescribirlo fallaba el análisis (`invalid_override`) y su uso externo dispara `visible_for_testing` | El método del controlador se llama `save` |
| **`Notifier` sigue vivo tras el `dispose` del contenedor** | La carga asíncrona intentaba escribir el estado en un provider ya desechado | Se comprueba `ref.mounted` después del `await` (patrón general de Riverpod 3) |
| **`shared_preferences` es asíncrono aunque use mocks** | `SharedPreferences.getInstance()` devuelve un futuro también en los tests | En los tests se espera unos milisegundos antes de leer el estado |
| **El CSV para Excel en español** | Con coma como separador, Excel lo abre en una sola columna; sin BOM rompe los acentos | El CSV usa separador `;` y **UTF-8 con BOM** (`addBom: true` de `package:csv`) |
| **El icono de la app** | `flutter_launcher_icons` sería una dependencia nueva solo para generar 5 PNG | Los iconos se generaron con .NET `System.Drawing` (fondo redondeado del color semilla y signo `$`), sin dependencias nuevas |

### Decisiones de la Fase 8

| Tema | Decisión |
|---|---|
| **Moneda configurable** | Símbolo (texto libre, máx. 4), decimales (0-2) y posición del símbolo (antes/después). `Formatters.money` la aplica **globalmente** para que ningún widget tenga que recibir los ajustes en cascada |
| **Tema persistente** | Claro / Oscuro / Del sistema, guardado en `shared_preferences` junto con la moneda |
| **Exportar CSV** | Genera `gastos.csv` en el directorio temporal y abre la **hoja de compartir** de Android (`share_plus`), sin permisos de almacenamiento |
| **Borrar todos los datos** | Doble confirmación; borra movimientos y presupuestos y **restaura las categorías por defecto**. Los ajustes se conservan |
| **Ajustes fuera del shell** | Ruta `/ajustes`, entrada nueva en el menú de Inicio junto a «Categorías» |

---

## 10b. Pendientes técnicos (post-Fase 8)

Mejoras de empaquetado y respaldo hechas **con autorización del usuario** una
vez cerradas las 8 fases del documento. **131 tests** y `flutter analyze` sin errores.

### CSV con presupuestos

| Tema | Decisión |
|---|---|
| **El CSV ahora incluye los presupuestos** | El histórico exportado sirve de respaldo completo: después de los movimientos se añade una fila por presupuesto con el **mismo esquema**: Fecha = mes `MM/yyyy`, Tipo = `Presupuesto`, Monto = límite, Nota = vacía |
| **`CsvExportService` recibe también `budgets`** | Constructor con `required this.budgets` (`BudgetRepository`) y provider `csvExportServiceProvider` pasando `budgets: ref.watch(budgetRepositoryProvider)` |
| **`BudgetRepository.getAll()` nuevo** | No existía (solo había consultas por mes): se añade, ordenado por año, mes y categoría |
| **Orden de las filas** | Movimientos en orden cronológico y, al final, todos los presupuestos ordenados por mes |

### Icono adaptativo

| Tema | Decisión |
|---|---|
| **Adaptive icon (Android 8+)** | `res/mipmap-anydpi-v26/ic_launcher.xml` e `ic_launcher_round.xml` con `<adaptive-icon>`: background = color `#00696D` (`values/colors.xml`) y foreground = PNG con el `$` blanco centrado (~40 % del canvas, dentro de la zona segura del icono adaptativo) |
| **Foregrounds por densidad** | mdpi 108, hdpi 162, xhdpi 216, xxhdpi 324, xxxhdpi 432 px, generados con .NET `System.Drawing` (misma técnica del §10), sin dependencias nuevas |
| **Manifest** | Se añade `android:roundIcon="@mipmap/ic_launcher_round"`; los PNG `ic_launcher.png` previos siguen sirviendo para Android < 8 |
| **Verificado en emulador** | El launcher muestra el icono teal con el glifo blanco; el APK contiene `mipmap/ic_launcher_foreground`, `color/ic_launcher_background` y ambos XML adaptativos |

### Firma de release

| Tema | Decisión |
|---|---|
| **Keystore propio** | `android/keystore/gastos-release.keystore` (PKCS12, RSA 2048, validez 10.000 días), alias `gastos`, generado con el `keytool` del JDK 25 |
| **Contraseñas** | `gastos2026` para store y key (queda anotada aquí a propósito: es un proyecto personal; **no** se sube al repo) |
| **`android/key.properties` no versionado** | Guarda alias, contraseñas y `storeFile`; `.gitignore` de `android/` ya excluía `key.properties` y `**/*.keystore` |
| **Gradle condicional** | `build.gradle.kts` carga `key.properties` si existe y crea el `signingConfig` release; si no existe, el release **cae a la firma de debug** para que la app compile en cualquier máquina (no publicar así) |
| **Ruta del keystore** | `storeFile` se resuelve con `rootProject.file(...)` porque el `file(...)` del módulo `app` resuelve relativo a `android/app/` y no encontraba el keystore |
| **APK generado** | `flutter build apk --release` → `app-release.apk` (62,3 MB), firma verificada con `apksigner verify` (V2, certificado `CN=Gastos`) |

### Verificación en emulador (build release)

| Verificación | Resultado |
|---|---|
| Instalación | Requiere **desinstalar antes** el debug: al cambiar de firma Android rechaza la actualización (`INSTALL_FAILED_UPDATE_INCOMPATIBLE`) |
| Registro de gasto y presupuesto | Gasto de $3,50 en Comida y presupuesto de $10,00 creados desde la UI del release; Inicio muestra `-$3,50` y Presupuestos `$3,50 de $10,00 (35 %)` |
| Exportar CSV | La hoja de compartir abre con `gastos.csv` generándose sin errores con un presupuesto en la base: el cableado del provider con `budgets` funciona |
| Contenido del CSV | Cubierto por los tests unitarios (el build release no es inspeccionable con `run-as` ni con `adb root` en imágenes de producción) |
| Logcat | Sin errores de la app (solo avisos del sistema durante la instalación) |
| Icono | Teal `#00696D` + glifo blanco confirmados por análisis de píxeles del launcher |

> **Nota:** al reinstalar se pierde el estado local (tema vuelve a "Del sistema").
> Es el comportamiento esperado tras un cambio de firma.

---

## 11. Estructura

- `lib/core/router.dart` contiene también el `AppShell` (barra inferior) para no
  desviar la estructura de carpetas definida en §5 del documento.
- `lib/core/formatters.dart` y `lib/core/constants.dart` se crean en Fase 1
  (figuran en §5 del documento) aunque solo se usen a partir de las fases 2, 4 y 8.
- `lib/core/budget_progress.dart` (Fase 2): clase pura con los porcentajes y
  estados de un presupuesto. Existe aparte para poder testear los umbrales del
  §7.5 sin base de datos, como pide §9.
- `lib/core/constants.dart` también alberga `TransactionType` (gasto/ingreso) y
  `CategoryVisuals` (set de 30 iconos, paleta de 12 colores y conversión
  codePoint ↔ `IconData`), que son el vocabulario compartido entre la base de
  datos, los repositorios y la interfaz.
- El menú superior de Inicio (Categorías / Ajustes) se añade en la **Fase 5**, cuando
  exista la pantalla de Categorías; en Fase 1 solo existen las 4 pestañas.

---

## 12. Estado de las fases

| Fase | Estado | Notas |
|---|---|---|
| 1 | ✅ Completada | `ProviderScope`, `go_router` con `StatefulShellRoute.indexedStack`, temas claro/oscuro, 4 pestañas vacías navegables, `compileSdk 37` + desugaring configurados |
| 2 | ✅ Completada | 3 tablas drift + migración + 12 categorías por defecto, 3 repositorios, 4 archivos de providers, **41 tests** (base en memoria) y `flutter analyze` sin errores |
| 3 | ✅ Completada | Alta/edición de movimientos (formulario con monto en centavos, tipo, categoría, fecha y nota), alerta de presupuesto 80 %/100 %, historial agrupado por día con selector de mes, filtros por tipo/categoría, búsqueda por nota, swipe para borrar y "Deshacer", FAB de Inicio, **58 tests** y `flutter analyze` sin errores |
| 4 | ✅ Completada | Pantalla de Inicio con selector de mes, tarjeta de resumen (ingresos, gastos y balance con color), últimos 5 movimientos del mes, estado vacío y FAB, **68 tests** y `flutter analyze` sin errores |
| 5 | ✅ Completada | Listado de categorías por tipo (pestañas Gastos/Ingresos), alta y edición con nombre + icono (30 iconos) + color (12 colores), borrado con confirmación y reasignación al "Otros", categoría "Otros" de solo lectura, menú de Categorías en Inicio, **81 tests** y `flutter analyze` sin errores |
| 6 | ✅ Completada | Gráfico circular de gastos por categoría con leyenda y porcentajes, gráfico de barras de ingresos vs gastos de los últimos 6 meses, texto con la categoría en la que más se gastó, porcentajes que suman 100 y actualización en vivo, **95 tests** y `flutter analyze` sin errores |
| 7 | ✅ Completada | Listado de presupuestos por categoría con barra de progreso (verde < 70 %, amarillo 70-99 %, rojo ≥ 100 %), alta/edición/borrado del límite, notificaciones locales del 80 % y del 100 % con permiso `POST_NOTIFICATIONS`, **107 tests** y `flutter analyze` sin errores |
| 8 | ✅ Completada | Ajustes: moneda configurable (símbolo, decimales 0-2, posición), tema persistente claro/oscuro/sistema, exportación a CSV con hoja de compartir, borrado de todos los datos con doble confirmación, icono de la app, **129 tests** y `flutter analyze` sin errores |
| — | ✅ Pendientes técnicos | Post-Fase 8, con autorización del usuario: CSV con presupuestos, icono adaptativo y **APK release firmado** (`app-release.apk`, verificado con `apksigner`). **131 tests** y `flutter analyze` sin errores. Ver NOTAS.md §10b |
| 9 | ✅ Completada | Migración a la nube (autorizada por el usuario, supera el §12 local del documento original): Firebase Auth (Google + correo/contraseña), Firestore por usuario, bloqueo con huella/PIN, reglas de seguridad, ids `String`, **104 tests** con repos en memoria |
| 10 | ✅ Completada | Botón de quitar movimiento en Inicio e Historial, sección **Deudas** (pendiente/vencido/pagada, prioridad, días para pagar), icono nuevo con billetera, **104 tests** y `flutter analyze` sin errores |
| 11 | ✅ Completada | Carga sin quedadas: esqueletos de carga en vez de ruedita, timeout de 12 s con estado de error y botón Reintentar, caché en disco de Firestore (arranque instantáneo y uso sin internet), tiempo límite en el bloqueo biométrico y en todas las consultas, y revisión visual de las 10 pantallas (claro/oscuro, pantalla angosta y letra grande), **106 tests** y `flutter analyze` sin errores |

---

## 13. Fase 9: migración a Firebase (nov-2026)

Con autorización del usuario la app dejó de ser local (drift/SQLite) y ahora
usa **Firebase Auth + Firestore**, con privacidad por cuenta.

### Stack

- `firebase_core 4.15.2`, `firebase_auth 6.7.1`, `cloud_firestore 6.10.2`,
  `google_sign_in 7.2.0`, `local_auth 2.3.0` (drift eliminado).
- El plugin `com.google.gms.google-services` 4.4.4 lee
  `android/app/google-services.json` (commiteado: el repo es privado; la
  seguridad real la dan las reglas de Firestore).

### Datos

- Colecciones: `users/{uid}/transactions`, `users/{uid}/categories`,
  `users/{uid}/budgets`, `users/{uid}/debts` (Fase 10).
- Los ids pasaron de `int` a `String` (doc ids de Firestore). Modelos planos en
  `lib/data/models.dart` con `toMap`/`fromMap`; fechas como epoch millis.
- El id del documento de presupuesto es determinista
  (`Budget.docId = {categoryId}_{yyyyMM}`): no hay duplicados entre
  dispositivos. En deudas el id lo asigna Firestore.
- Totales y filtros se calculan **en el cliente** desde la consulta del rango
  del mes: pocos documentos por mes y funciona igual sin conexión (caché
  offline de Firestore).
- `cloud_firestore` también exporta una clase `Transaction`: donde se importan
  ambos se usa `import ... as fs`.

### Autenticación

- `lib/services/auth_service.dart`: correo/contraseña (registro + login) y
  Google. Las contraseñas las gestiona Firebase Auth; la app nunca las guarda.
- `google_sign_in` 7: `authenticate()` ya no devuelve `null`; en cancelación
  lanza `GoogleSignInException` con código `canceled` (se traduce a `null`).
  `account.authentication` es síncrono.
- El router (`/login` + `refreshListenable`) decide por sesión; el `redirect`
  además consulta `auth.currentUser` porque el stream puede tardar una
  emisión.
- `UserBootstrapService.ensureReady(uid)`: crea `users/{uid}` y siembra las 12
  categorías por defecto la primera vez (interfaz `UserBootstrapper` para
  testearla sin Firebase).

### Seguridad

- `firestore.rules`: cada usuario solo lee y escribe dentro de
  `users/{su-uid}`. **El usuario debe pegarlas en la consola de Firebase
  (Firestore → Reglas) y publicarlas.**
- Bloqueo de app con huella/PIN (`local_auth`, `FlutterFragmentActivity`):
  ajuste `appLockEnabled` persistido; pantalla de bloqueo al arrancar; si el
  teléfono no tiene huella/PIN configurado, falla abierta para no dejar la app
  inaccesible.
- Keystore de release no versionado (`android/keystore/`, storepass
  `gastos2026`); SHA-1 de release y debug registrados en Firebase.

### Tests

- `test/support/fakes.dart`: `FakeStore` + repositorios en memoria (categorías,
  movimientos, presupuestos, deudas) con los mismos contratos que Firestore,
  `FakeAuthService`, `FakeUser`, `FakeBootstrapService`,
  `FakeNotificationService` y `TestHarness` (contenedor de Riverpod con todos
  los overrides). Ningún test toca la red ni Firebase.
- Hallazgo: los streams en memoria deben emitir el **estado inicial al
  escuchar** (como `snapshots()` de Firestore), o los `.first` se cuelgan.

---

## 14. Fase 10: mejoras pedidas (nov-2026)

- **Quitar un movimiento**: botón (X) en cada ficha, en Inicio (con
  confirmación) e Historial (reutiliza borrar con "Deshacer").
- **Deudas** (pestaña nueva): modelo `Debt` (nombre, monto en centavos, fecha
  límite, prioridad baja/media/alta, pagada, nota) en `users/{uid}/debts`.
  Tarjetas con estado **Pendiente / Vencida / Pagada**, "faltan N días para
  pagar" (o "venció hace N días"), orden por prioridad + fecha de pago, marcar
  pagada con confirmación, editar y eliminar.
- **Categorías personalizadas**: ya existían (menú de Inicio → Categorías);
  se verificaron con los tests de la Fase 5.
- Icono nuevo: arte de billetera del usuario (`icono_app.png`, recortado
  automáticamente), foregrounds adaptativos por densidad y color de fondo
  negro (`#000000`).

---

## 15. Fase 11: carga sin rueditas y sin bloqueos (nov-2026)

El usuario reportó que "todo sale cargando y se queda así". Causas y arreglo:

### Qué pasaba

1. Las pantallas mostraban un `CircularProgressIndicator` **sin límite de
   tiempo**: si Firestore no contestaba (sin internet, reglas sin publicar,
   red lenta), la ruedita se quedaba girando para siempre.
2. Firestore solo mantenía **caché en memoria**: en cada arranque había que
   volver a descargar todo, y sin conexión no había nada que mostrar.
3. El bloqueo biométrico podía quedar esperando al sistema indefinidamente.

### Qué se hizo

- **`lib/widgets/skeleton.dart`**: esqueletos de carga con la forma real de lo
  que va a aparecer (resumen, filas de movimiento, tarjetas, chips). El
  barrido de luz es de **una sola pasada** (no infinito) para que los tests
  puedan seguir usando `pumpAndSettle`.
- **`lib/core/cloud_async.dart`**: `withInitialTimeout()` (12 s) en todos los
  streams de la nube. Si no llega el primer dato, la pantalla pasa a un
  estado de error **amigable** con botón **Reintentar**
  (`CloudErrorState`), en vez de quedarse cargando. El stream no se cierra:
  si más tarde llegan datos, la pantalla se recupera sola.
  - **Corrección importante:** `Stream.timeout` también dispara cuando hay un
    silencio **después** de haber cargado (Firestore solo emite cuando algo
    cambia), así que la pantalla volvía a "error" a los 12 s y había que pulsar
    Reintentar una y otra vez. Ahora el tiempo límite es **solo hasta el primer
    dato**; los silencios posteriores son normales. Hay un test que lo fija
    (`test/core/cloud_async_test.dart`).
- **Auto-reintento**: los estados de error (`CloudErrorState` y la tarjeta del
  resumen de Inicio) vuelven a pedir los datos solos cada 6 s mientras sigan
  visibles. Así, al volver a una pantalla o cuando la red se recupera, la app
  se arregla sin que el usuario pulse nada.
- **Caché en disco de Firestore** (`main.dart`):
  `settings = Settings(persistenceEnabled: true, cacheSizeBytes: UNLIMITED)`.
  La app abre al instante con los datos descargados y funciona sin internet;
  al volver la red, sincroniza sola.
- **Bloqueo biométrico con tiempo límite** (45 s) para que la pantalla de
  bloqueo nunca se quede esperando al sistema.
- **Consultas puntuales y servicios con tiempo límite** (`withTimeout`, 12 s):
  un movimiento, una categoría, un presupuesto, una deuda, el CSV y el borrado
  de datos. El login espera como máximo 30 s y la preparación de la cuenta
  nueva 20 s.
- Se mantienen las rueditas pequeñas **dentro de los botones** (guardar,
  exportar): esas son acciones del usuario, no cargas de contenido.

### Revisión visual (todas las pantallas)

- **`test/screenshots_test.dart`** genera un PNG por pantalla (login, inicio,
  historial, estadísticas, presupuestos, categorías, deudas, formulario de
  deuda, ajustes, formulario de movimiento y estado de error) en la carpeta
  temporal del sistema. Además **falla si alguna pantalla se desborda**, así
  que sirve de red de seguridad.
- **`test/visual_stress_test.dart`**: monta las 10 pantallas con pantalla
  angosta (320 dp), letra grande del sistema (130 %) y **tema claro y oscuro**;
  si algo se desborda, el test falla.
- Desbordes encontrados y corregidos: el nombre del día en el Historial
  (ahora se recorta con puntos suspensivos) y la leyenda del gráfico de barras
  de Estadísticas (ahora baja de línea con `Wrap`).
- **Menú inferior**: con 5 pestañas y nombres largos, "Estadísticas" y
  "Presupuestos" se partían en dos líneas y se cortaban. Se ajustó la letra
  (10) y el alto de la barra (80) para que quepan completos.
- **Inicio** muestra una tarjeta de error con **Reintentar** (tanto el resumen
  como los movimientos) en vez de ceros engañosos.
- **Formularios** (movimiento, deuda, categoría, presupuesto): usan esqueletos
  mientras cargan y, si la nube falla, avisan y dejan seguir escribiendo; ya no
  pueden quedarse con la ruedita para siempre.
- El estado de error recuerda revisar que las **reglas de Firestore** estén
  publicadas (es la causa típica de `PERMISSION_DENIED`).
- Total: **108 tests** y `flutter analyze` sin errores.

## 16. Fase 12: preparación para Play Store (nov-2026)

### Eliminación de cuenta (obligatoria en Play Store)

- **`lib/services/account_deletion_service.dart`**: `AccountDeletionService`
  hace la operación completa en orden seguro:
  1. **Reautentica** al usuario (Firebase lo exige). Con correo/contraseña pide
     la contraseña; con Google abre el diálogo de Google.
  2. Borra por lotes las colecciones `transactions`, `budgets`, `categories` y
     `debts` de `users/{uid}` y, por último, el documento del usuario
     (Firestore no borra subcolecciones al borrar el padre).
  3. Borra la cuenta de Firebase Auth.
  - Si la verificación falla, **no se borra nada**.
  - Todos los pasos tienen tiempo límite y los errores se traducen a mensajes
    claros en español.
- **Ajustes → Cuenta → Eliminar cuenta**: aviso de lo que se borra (doble
  confirmación) y, según el tipo de cuenta, contraseña o diálogo de Google.
- Tests: `test/widgets/settings_screen_test.dart` cubre el flujo, la
  cancelación y el mensaje de error. Total: **110 tests** verdes.
- **Web**: `docs/eliminar-cuenta.html` y `docs/privacidad.html` listos para
  publicar (GitHub Pages, Firebase Hosting o Google Sites). El correo de
  contacto está en ambas páginas.
  - **Publicadas** en GitHub Pages (repo público `Crissxxj/gastos-legal`):
    `https://crissxxj.github.io/gastos-legal/privacidad.html` y
    `https://crissxxj.github.io/gastos-legal/eliminar-cuenta.html`.
  - En la app, Ajustes → Acerca de → Política de privacidad abre el enlace
    (`url_launcher`).

### Pendiente antes de publicar

1. Publicar las dos páginas y poner sus URL en Play Console.
2. Registrar la **SHA-1 de Play App Signing** en Firebase (si no, Google
   Sign-In falla con `DEVELOPER_ERROR`).
3. Subir el `.aab` a prueba interna y probar el borrado de cuenta con una
   cuenta de prueba (correo y Google).
4. Ficha: icono 512×512, gráfico 1024×500 y capturas reales.



