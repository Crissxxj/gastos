# Ficha de Play Store — Gastos

Textos y respuestas listas para copiar en Play Console.

## Nombre de la app (máx. 30 caracteres)

```
Gastos – Finanzas personales
```

Alternativas: `Gastos: control de dinero` · `Gastos – Mis finanzas`

## Descripción corta (máx. 80 caracteres)

```
Registra ingresos y gastos, controla presupuestos y deudas. Sin anuncios.
```

## Descripción completa (máx. 4000 caracteres)

```
Gastos es tu registro personal de dinero, simple y privado. Anota lo que entra
y lo que sale, organiza tus gastos por categorías y descubre en qué se te va
el mes, sin anuncios y sin complicaciones.

¿QUÉ PUEDES HACER?

• Registrar ingresos y gastos en segundos, con fecha, categoría y una nota
  opcional.
• Ver el resumen del mes: cuánto entró, cuánto salió y cuánto te queda.
• Consultar el historial completo y filtrarlo por mes y por tipo.
• Entender tus gastos con estadísticas claras: gráfico por categoría y
  comparación de los últimos meses.
• Crear presupuestos mensuales por categoría y recibir un aviso cuando llegas
  al 80 % y cuando superas el 100 %.
• Llevar tus deudas: monto, fecha de pago, prioridad y marca de pagada.
• Crear tus propias categorías con el icono y el color que quieras.
• Exportar todo a CSV para abrirlo en Excel o Google Sheets.

TU INFORMACIÓN, PRIVADA

• Cada cuenta tiene sus propios datos: nadie más puede verlos.
• Puedes entrar con tu cuenta de Google o con correo y contraseña.
• Bloqueo con huella, rostro o PIN del teléfono al abrir la app.
• Funciona sin conexión: lo que anotas se guarda en el teléfono y se
  sincroniza cuando vuelve el internet.
• Sin anuncios, sin rastreadores y sin venta de datos.

FÁCIL DE EMPEZAR

1. Entra con Google o crea una cuenta con tu correo.
2. Anota tu primer gasto.
3. Revisa tu resumen y crea un presupuesto para el mes.

Gastos no es un banco ni un servicio financiero: es una libreta de cuentas
personal. Tú decides qué registrar.

¿Dudas o sugerencias? Escríbenos a 0955092903@aitec.edu.ec
```

## Categoría y contacto

| Campo | Valor |
|---|---|
| Categoría | Finanzas |
| Etiquetas | Finanzas personales, Presupuesto, Ahorro |
| Correo de contacto | 0955092903@aitec.edu.ec |
| Sitio web | https://crissxxj.github.io/gastos-legal/ |
| Política de privacidad | https://crissxxj.github.io/gastos-legal/privacidad.html |
| Eliminación de cuenta | https://crissxxj.github.io/gastos-legal/eliminar-cuenta.html |

## Seguridad de los datos (formulario de Play)

- **¿La app recoge o comparte datos?** Sí, recoge datos.
- **Datos recogidos:**
  - *Información personal* → Correo electrónico: recogido, no compartido,
    para gestionar la cuenta. Obligatorio.
  - *Información personal* → Nombre: recogido (solo con Google), no
    compartido, para la cuenta. Opcional.
  - *Información financiera* → Otros datos financieros: recogido (los
    movimientos, presupuestos y deudas que escribe el usuario), no
    compartido, para el funcionamiento de la app. Obligatorio.
  - *Actividad en la app* → Otra actividad: no se recoge analítica.
- **¿Los datos se cifran en tránsito?** Sí (HTTPS/TLS de Firebase).
- **¿El usuario puede pedir que se borren sus datos?** Sí: desde la app
  (Ajustes → Cuenta → Eliminar cuenta) y por la web.
- **¿Se comparten datos con terceros?** No. Google Firebase actúa como
  proveedor de infraestructura.
- **¿Hay anuncios?** No.
- **¿Hay compras dentro de la app?** No.

## Clasificación de contenido

- Categoría: **Todos / PEGI 3**.
- No contiene violencia, sexo, drogas, apuestas ni lenguaje soez.
- No permite compras ni interacción entre usuarios.

## Acceso para el revisor

Crear una cuenta de prueba **con correo y contraseña** (Google Sign-In no
funciona en los dispositivos de revisión) y facilitar:

```
Correo:    revisor@gastos-demo.com
Contraseña: (la que se cree)
```

Pasos: iniciar sesión → Inicio muestra el resumen → pestaña Movimientos →
Estadísticas → Presupuestos → Deudas → Ajustes. Para probar el borrado de
cuenta, usar una cuenta de prueba desechable.

## Capturas necesarias

- Mínimo **2** capturas de teléfono (recomendado 4-8), formato PNG o JPEG,
  entre 320 y 3840 px de lado, sin transparencia.
- Deben ser capturas **reales** del teléfono (las de `test/` no sirven: la
  fuente de prueba sale en bloques).
- Sugerencia de orden: Inicio con datos, Movimientos, Estadísticas,
  Presupuestos, Deudas, Ajustes.

## Archivos listos

| Archivo | Uso |
|---|---|
| `build/app/outputs/bundle/release/app-release.aab` | Subir a Play Console |
| `playstore/icono-512.png` | Icono de la ficha (512×512) |
| `playstore/grafico-1024x500.png` | Gráfico destacado (1024×500) |
| `docs/privacidad.html` | Política de privacidad |
| `docs/eliminar-cuenta.html` | Página de eliminación de cuenta |
