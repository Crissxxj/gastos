import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import 'settings_provider.dart';

/// Comprueba si el teléfono puede pedir huella, rostro o PIN de pantalla.
///
/// Con `biometricOnly: false` Android también acepta el patrón/PIN del
/// sistema como alternativa a la huella.
Future<bool> canUseDeviceLock([LocalAuthentication? auth]) async {
  try {
    final localAuth = auth ?? LocalAuthentication();
    final supported = await localAuth.isDeviceSupported();
    final canCheck = await localAuth.canCheckBiometrics;
    return supported || canCheck;
  } catch (_) {
    return false;
  }
}

/// Intenta autenticar con la biometría o el PIN del teléfono.
///
/// Devuelve `true` si el desbloqueo fue correcto. Si el sistema no responde
/// (por ejemplo, no hay huella configurada), se rinde a los [timeout]
/// segundos para no dejar la pantalla bloqueada con la ruedita (Fase 11).
Future<bool> authenticateDeviceLock({
  Duration timeout = const Duration(seconds: 45),
}) async {
  final auth = LocalAuthentication();
  try {
    return await auth
        .authenticate(
          localizedReason:
              'Usa tu huella, rostro o PIN del teléfono para entrar',
          options: const AuthenticationOptions(
            stickyAuth: true,
            biometricOnly: false,
          ),
        )
        .timeout(timeout);
  } catch (_) {
    return false;
  }
}

/// Estado del bloqueo de la app (Fase 9).
///
/// Arranca **bloqueada** si el usuario activó el bloqueo en Ajustes y el
/// teléfono admite huella/PIN; se desbloquea autenticando y vuelve a
/// bloquearse en cada arranque de la app.
class LockController extends Notifier<bool> {
  bool _checked = false;
  bool _deviceSupportsLock = false;

  @override
  bool build() {
    final settings = ref.watch(settingsProvider);
    if (!settings.appLockEnabled) return false;

    // Primera evaluación: se asume bloqueado mientras se comprueba el
    // dispositivo en segundo plano.
    if (!_checked) {
      _checked = true;
      unawaited(_checkDevice());
      return true;
    }

    // Sin huella ni PIN configurado no se puede bloquear: fallar abierto
    // evita dejar la app inaccesible (la privacidad real está en la cuenta).
    return _deviceSupportsLock;
  }

  Future<void> _checkDevice() async {
    _deviceSupportsLock = await canUseDeviceLock();
    // Relanza build() con la comprobación hecha.
    ref.notifyListeners();
  }

  /// Desbloquea tras autenticar con el dispositivo.
  void unlock() => state = false;

  /// Bloquea de nuevo (por ejemplo, al pausar la app).
  void lock() => state = true;
}

/// `true` mientras la app esté bloqueada tras arrancar.
final lockedProvider = NotifierProvider<LockController, bool>(
  LockController.new,
);
