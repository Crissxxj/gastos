import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Servicio de notificaciones locales (§7.5).
///
/// Envuelve `flutter_local_notifications` para que el resto de la app no
/// dependa del plugin (y para poder sustituirlo en los tests).
class NotificationService {
  NotificationService({this.plugin});

  final FlutterLocalNotificationsPlugin? plugin;
  FlutterLocalNotificationsPlugin? _resolved;

  /// Plugin ya resuelto (se crea la primera vez, no en el constructor).
  FlutterLocalNotificationsPlugin get _notifications =>
      _resolved ??= plugin ?? FlutterLocalNotificationsPlugin();

  /// Identificador del canal de Android.
  static const String channelId = 'presupuestos';

  /// Nombre del canal de Android.
  static const String channelName = 'Alertas de presupuesto';

  Future<void>? _initialization;
  bool _permissionRequested = false;

  /// Inicializa el plugin. Es idempotente: se puede llamar varias veces.
  Future<void> initialize() async {
    _initialization ??= _notifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    await _initialization;
  }

  /// Indica si el usuario tiene concedidos los permisos de notificación.
  Future<bool> areEnabled() async {
    await initialize();
    final android = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.areNotificationsEnabled() ?? false;
  }

  /// Pide el permiso de notificaciones (Android 13+).
  ///
  /// Se pide **tras una interacción del usuario** (al crear el primer
  /// presupuesto): Android 13+ deniega el permiso si se solicita al arrancar
  /// la app. Además solo se pregunta una vez por sesión.
  Future<bool> requestPermission() async {
    await initialize();

    if (_permissionRequested) return await areEnabled();
    _permissionRequested = true;

    final android = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final granted = await android?.requestNotificationsPermission();
    return granted ?? false;
  }

  /// Muestra la alerta de presupuesto en la notificación del sistema.
  Future<void> showBudgetAlert({
    required int id,
    required String title,
    required String body,
  }) async {
    await initialize();

    await _notifications.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }
}
