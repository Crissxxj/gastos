# Instrucciones para construir la app "Gastos" (Android, Flutter)

> Este documento está escrito para que una IA de programación (Claude Code, Cursor, Copilot Agent, etc.) construya la app completa por fases. Léelo entero antes de escribir código y trabaja **una fase a la vez**.

---

## 1. Objetivo

App Android para registrar ingresos y gastos, ver estadísticas y controlar presupuestos mensuales. Funciona **100% offline**; los datos se guardan en el teléfono.

## 2. Reglas para la IA

1. Trabaja por fases (sección 8). Al terminar una fase: ejecuta `flutter analyze`, corrige errores y avisa qué quedó hecho. No avances a la siguiente fase sin confirmación.
2. No agregues funciones que no estén en este documento.
3. Código en inglés (clases, variables); textos visibles para el usuario en **español**.
4. Usa null safety, `const` donde se pueda y widgets pequeños y reutilizables.
5. Ninguna lógica de negocio dentro de los widgets: va en repositorios y providers.
6. Los montos se guardan como **enteros en centavos** (`int`), nunca como `double`.
7. Si algo es ambiguo, elige la opción más simple y déjala anotada en `NOTAS.md`.
8. Si una versión de paquete falla, usa la última estable compatible y anótalo.

## 3. Stack

| Necesidad | Paquete |
|---|---|
| Framework | Flutter (estable) + Dart |
| Base de datos local | `drift`, `drift_flutter`, `sqlite3_flutter_libs` |
| Estado | `flutter_riverpod` |
| Navegación | `go_router` |
| Gráficos | `fl_chart` |
| Notificaciones | `flutter_local_notifications` |
| Fechas y moneda | `intl` |
| Preferencias | `shared_preferences` |
| Exportar/compartir | `csv`, `share_plus`, `path_provider` |
| Generación de código | `build_runner`, `drift_dev` |

## 4. Preparación del proyecto

```bash
flutter create --org com.tunombre --platforms android gastos
cd gastos

flutter pub add drift drift_flutter sqlite3_flutter_libs flutter_riverpod go_router fl_chart flutter_local_notifications intl shared_preferences csv share_plus path_provider
flutter pub add --dev drift_dev build_runner

flutter doctor
flutter analyze
```

Comando para regenerar código de drift cada vez que cambies tablas:

```bash
dart run build_runner build --delete-conflicting-outputs
```

## 5. Estructura de carpetas

```
lib/
  main.dart
  app.dart                    (MaterialApp.router, temas)
  core/
    theme.dart
    router.dart
    formatters.dart           (moneda y fechas)
    constants.dart
  data/
    database.dart             (drift: tablas y consultas)
    repositories/
      transaction_repository.dart
      category_repository.dart
      budget_repository.dart
  providers/
    database_provider.dart
    transaction_providers.dart
    category_providers.dart
    budget_providers.dart
    settings_provider.dart
  screens/
    home/
    add_transaction/
    history/
    stats/
    budgets/
    categories/
    settings/
  widgets/
    transaction_tile.dart
    category_chip.dart
    month_selector.dart
    amount_field.dart
    empty_state.dart
```

## 6. Modelo de datos (drift)

Tres tablas:

```dart
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 40)();
  IntColumn get iconCode => integer()();          // codePoint del icono
  IntColumn get colorValue => integer()();        // Color.value
  TextColumn get type => text()();                // 'expense' | 'income'
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
}

class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get amountCents => integer()();       // siempre positivo
  TextColumn get type => text()();                // 'expense' | 'income'
  IntColumn get categoryId => integer().references(Categories, #id)();
  DateTimeColumn get date => dateTime()();
  TextColumn get note => text().nullable()();
}

class Budgets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get categoryId => integer().references(Categories, #id)();
  IntColumn get limitCents => integer()();
  IntColumn get year => integer()();
  IntColumn get month => integer()();             // 1-12
  @override
  List<Set<Column>> get uniqueKeys => [{categoryId, year, month}];
}
```

**Categorías por defecto** (insertarlas en `onCreate` de la migración):

- Gasto: Comida, Transporte, Estudios, Ocio, Servicios, Salud, Ropa, Otros
- Ingreso: Mesada, Sueldo, Freelance, Otros

**Consultas necesarias:**

- Movimientos de un mes (ordenados por fecha descendente), con filtros opcionales por tipo, categoría y texto en la nota.
- Total de ingresos y de gastos de un mes.
- Total de gastos por categoría de un mes (para el gráfico circular).
- Totales por mes de los últimos 6 meses (para el gráfico de barras).
- Gasto acumulado de una categoría en un mes (para el progreso del presupuesto).

Al eliminar una categoría con movimientos: pide confirmación y reasigna esos movimientos a "Otros". No permitas borrar la categoría "Otros".

## 7. Pantallas y comportamiento

### 7.1 Inicio
- Selector de mes (flechas anterior/siguiente).
- Tarjeta de resumen: ingresos, gastos y balance del mes (balance en verde si es positivo, rojo si es negativo).
- Lista de los últimos 5 movimientos del mes.
- Botón flotante "+" que abre "Agregar movimiento".
- Estado vacío con mensaje amigable.

### 7.2 Agregar / editar movimiento
- Selector de tipo (Gasto / Ingreso) que cambia las categorías mostradas.
- Campo de monto con teclado numérico, validación > 0.
- Selector de categoría (chips con icono y color).
- Selector de fecha (por defecto hoy, no permitir fechas futuras más de 1 año).
- Nota opcional (máx. 100 caracteres).
- Botón guardar. Al guardar un gasto, revisar el presupuesto de esa categoría y lanzar alerta si corresponde (ver 7.5).

### 7.3 Historial
- Lista agrupada por día.
- Filtros: mes, tipo, categoría. Búsqueda por nota.
- Deslizar a la izquierda para eliminar (con opción de deshacer en un SnackBar); tocar para editar.

### 7.4 Estadísticas
- Gráfico circular de gastos por categoría del mes con leyenda y porcentajes.
- Gráfico de barras de ingresos vs gastos de los últimos 6 meses.
- Texto con la categoría en la que más se gastó.

### 7.5 Presupuestos
- Lista de categorías de gasto con su límite del mes y barra de progreso.
- Colores de la barra: verde < 70 %, amarillo 70-99 %, rojo ≥ 100 %.
- Crear/editar/eliminar el límite de una categoría.
- Notificación local cuando un gasto lleve la categoría a ≥ 80 % y otra cuando pase el 100 %. Pedir permiso de notificaciones en Android 13+.

### 7.6 Categorías
- Lista separada por tipo, con crear, editar y eliminar.
- Selector de icono (set fijo de unos 30 iconos de Material) y de color (paleta fija).

### 7.7 Ajustes
- Moneda (símbolo y formato; por defecto USD).
- Tema: claro, oscuro o del sistema.
- Exportar movimientos a CSV y compartirlo.
- Borrar todos los datos (con doble confirmación).

### Navegación
Barra inferior con 4 pestañas: **Inicio, Historial, Estadísticas, Presupuestos**. Categorías y Ajustes se abren desde un menú en la esquina superior del Inicio.

### Diseño
Material 3, tema claro y oscuro generados con `ColorScheme.fromSeed`, tipografía por defecto, bordes redondeados, buen espaciado. Todos los textos en español y fechas con `intl` en locale `es`.

## 8. Fases de construcción

Cada fase termina con `flutter analyze` sin errores y la app ejecutándose.

### Fase 1: Base
- Crear proyecto, instalar dependencias, estructura de carpetas.
- Configurar `ProviderScope`, `go_router`, temas claro/oscuro.
- **Criterio de aceptación:** la app abre con las 4 pestañas vacías y navega entre ellas.

### Fase 2: Base de datos
- Tablas, migración, categorías por defecto, repositorios y providers.
- Pruebas unitarias de los repositorios con base en memoria.
- **Criterio:** las pruebas pasan y las categorías por defecto existen al primer arranque.

### Fase 3: Movimientos
- Pantalla agregar/editar, historial con filtros, eliminar con deshacer.
- **Criterio:** puedo crear, editar y borrar movimientos y se reflejan en el historial.

### Fase 4: Inicio
- Selector de mes, resumen y últimos movimientos.
- **Criterio:** los totales cambian al agregar o borrar movimientos y al cambiar de mes.

### Fase 5: Categorías
- CRUD con iconos y colores, reasignación al borrar.
- **Criterio:** una categoría nueva aparece al crear un movimiento.

### Fase 6: Estadísticas
- Gráficos circular y de barras.
- **Criterio:** los gráficos coinciden con los datos del historial.

### Fase 7: Presupuestos y alertas
- CRUD de presupuestos, barras de progreso, notificaciones locales.
- **Criterio:** al pasar el 80 % de un presupuesto llega una notificación.

### Fase 8: Ajustes y cierre
- Moneda, tema persistente, exportar CSV, borrar datos.
- Revisar estados vacíos, errores y rendimiento.
- Ícono de la app y nombre final.
- **Criterio:** todas las funciones del MVP funcionan sin cierres inesperados.

## 9. Pruebas

- Pruebas unitarias: repositorios, cálculo de totales, porcentajes de presupuesto, formato de moneda.
- Pruebas de widget: pantalla agregar movimiento (validaciones) y tarjeta de resumen.
- Prueba manual en un teléfono real o emulador: crear 20+ movimientos en varios meses y revisar gráficos.

## 10. Generar el APK

```bash
flutter build apk --release
# Resultado: build/app/outputs/flutter-apk/app-release.apk
```

Para Play Store usa `flutter build appbundle` y configura una firma (keystore). **Guarda el keystore y su contraseña en un lugar seguro y nunca lo subas a GitHub.**

## 11. Control de versiones

- Inicializar Git en la fase 1 con un `.gitignore` de Flutter.
- Un commit por funcionalidad con mensajes claros (por ejemplo `feat: agregar historial con filtros`).
- Ramas sugeridas: `main` y una rama por fase (`fase-3-movimientos`).

## 12. Fuera del alcance (no hacer todavía)

Gastos recurrentes, metas de ahorro, login y nube, bloqueo con huella/PIN, widgets de pantalla de inicio, exportar a PDF, iOS.

## 13. Prompt de arranque para la IA

Copia y pega esto en tu herramienta de IA junto con este archivo:

```
Lee INSTRUCCIONES_APP_GASTOS.md completo. Vas a construir la app paso a paso.
Empieza solo con la Fase 1. Al terminar, ejecuta flutter analyze, resume lo que
hiciste y espera mi confirmación antes de pasar a la Fase 2. Respeta las reglas
de la sección 2 y no agregues nada de la sección 12.
```

Para continuar, usa: `Continúa con la Fase N siguiendo el documento.`

## 14. Mejoras futuras (después del MVP)

1. Gastos recurrentes con recordatorio
2. Metas de ahorro
3. Bloqueo con huella o PIN
4. Respaldo en la nube y login
5. Widget de pantalla de inicio
6. Exportar a PDF
