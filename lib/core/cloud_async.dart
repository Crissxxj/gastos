/// Datos que vienen de la nube (Fase 11).
///
/// La idea: si el servidor no contesta (sin internet, reglas sin publicar,
/// señal mala), la pantalla **no** se queda con la ruedita para siempre:
/// después de [kInitialDataTimeout] se avisa y se puede reintentar.
///
/// Importante: el tiempo límite es **solo hasta el primer dato**. Una vez que
/// la pantalla ya tiene información, un silencio normal (nadie movió nada) no
/// debe convertirla en error.
library;

import 'dart:async';

/// Tiempo que se espera el primer dato antes de avisar.
const Duration kInitialDataTimeout = Duration(seconds: 12);

/// Emite un error si el stream no entrega **su primer evento** en [timeout].
///
/// A diferencia de `Stream.timeout`, deja de contar en cuanto llega el primer
/// dato: los silencios posteriores (por ejemplo, un mes sin movimientos) son
/// normales y no deben mostrar un error.
///
/// El stream **no** se cierra al vencer el tiempo: si más tarde llegan datos
/// (por ejemplo, se recuperó la conexión), la pantalla vuelve a mostrarlos.
Stream<T> withInitialTimeout<T>(
  Stream<T> stream, {
  Duration timeout = kInitialDataTimeout,
}) {
  late final StreamController<T> controller;
  StreamSubscription<T>? subscription;
  Timer? timer;
  var receivedFirst = false;

  controller = StreamController<T>(
    onListen: () {
      timer = Timer(timeout, () {
        if (receivedFirst) return;
        controller.addError(
          TimeoutException(
            'La nube tardó demasiado en responder',
            timeout,
          ),
        );
      });

      subscription = stream.listen(
        (event) {
          receivedFirst = true;
          timer?.cancel();
          timer = null;
          controller.add(event);
        },
        onError: controller.addError,
        onDone: () {
          timer?.cancel();
          controller.close();
        },
      );
    },
    onPause: () => subscription?.pause(),
    onResume: () => subscription?.resume(),
    onCancel: () async {
      timer?.cancel();
      await subscription?.cancel();
    },
  );

  return controller.stream;
}

/// Lanza un error si el futuro no termina en [timeout].
///
/// Se usa en las consultas puntuales (un movimiento, una deuda, el CSV...) que
/// también pueden quedarse esperando al servidor indefinidamente.
Future<T> withTimeout<T>(
  Future<T> future, {
  Duration timeout = kInitialDataTimeout,
  String message = 'El servidor tardó demasiado en responder',
}) {
  return future.timeout(
    timeout,
    onTimeout: () => throw TimeoutException(message, timeout),
  );
}
