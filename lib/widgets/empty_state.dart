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
/// Avisa de que no se pudo cargar y ofrece **reintentar** a un toque, para
/// que la pantalla nunca se quede bloqueada.
class CloudErrorState extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.cloud_off,
      title: title,
      message: message,
      action: FilledButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh),
        label: const Text('Reintentar'),
      ),
    );
  }
}
