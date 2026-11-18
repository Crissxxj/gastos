/// Utilidades para los datos que vienen de la nube (Fase 11).
///
/// La idea: si el servidor no contesta (sin internet, reglas sin publicar,
/// señal mala), la pantalla **no** se queda con la ruedita para siempre:
/// después de [initialTimeout] se avisa y se puede reintentar.
library;

/// Tiempo que se espera el primer dato antes de avisar.
const Duration kInitialDataTimeout = Duration(seconds: 12);

/// Emite un error si el stream no entrega ningún evento en [timeout].
///
/// El stream **no** se cierra: si más tarde llegan datos (por ejemplo, se
/// recuperó la conexión), la pantalla vuelve a mostrar la información con
/// normalidad.
Stream<T> withInitialTimeout<T>(
  Stream<T> stream, {
  Duration timeout = kInitialDataTimeout,
}) {
  return stream.timeout(timeout);
}
