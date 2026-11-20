import 'dart:async';

import 'package:flutter/material.dart';

/// Estado vacío reutilizable (mensaje amigable + acción opcional).
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            if (action != null) ...[
              const SizedBox(height: 24),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Estado de error de los datos que vienen de la nube (Fase 11).
///
/// Avisa de que no se pudo cargar y ofrece **reintentar** a un toque. Además
/// **reintenta solo** cada pocos segundos: así, si la red vuelve o el problema
/// era temporal, la pantalla se recupera sin que el usuario tenga que pulsar
/// nada (y al volver a la pantalla también se vuelve a intentar).
class CloudErrorState extends StatefulWidget {
  const CloudErrorState({
    required this.onRetry,
    this.title = 'No se pudo cargar la información',
    this.message =
        'Revisa tu conexión a internet e inténtalo otra vez. Si ya tenías '
        'datos, se recuperarán solos en cuanto vuelva la red. Si el problema '
        'sigue, revisa que las reglas de Firestore estén publicadas.',
    super.key,
  });

  /// Vuelve a pedir los datos.
  final VoidCallback onRetry;

  final String title;
  final String message;

  @override
  State<CloudErrorState> createState() => _CloudErrorStateState();
}

class _CloudErrorStateState extends State<CloudErrorState> {
  Timer? _retryTimer;

  @override
  void initState() {
    super.initState();
    _scheduleRetry();
  }

  /// Reintenta solo mientras la pantalla siga mostrando el error.
  void _scheduleRetry() {
    _retryTimer?.cancel();
    _retryTimer = Timer(const Duration(seconds: 6), () {
      if (!mounted) return;
      widget.onRetry();
      _scheduleRetry();
    });
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return EmptyState(
      icon: Icons.cloud_off,
      title: widget.title,
      message: widget.message,
      action: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton.icon(
            onPressed: () {
              widget.onRetry();
              _scheduleRetry();
            },
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'),
          ),
          const SizedBox(height: 12),
          Text(
            'Reintentando automáticamente…',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
