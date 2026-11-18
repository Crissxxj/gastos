import 'package:flutter/material.dart';

/// Esqueletos de carga (Fase 11).
///
/// En lugar de una ruedita que no dice nada, se muestran bloques grises con
/// la **forma** de lo que va a aparecer: así el usuario sabe qué esperar y la
/// pantalla no se siente "rota".
///
/// La animación es un barrido de luz de una sola pasada (no infinita): así
/// los tests siguen pudiendo usar `pumpAndSettle`.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 16,
    this.radius = 8,
    this.circular = false,
  });

  /// Ancho del bloque (`null` = se estira).
  final double? width;

  /// Alto del bloque.
  final double height;

  /// Radio de las esquinas.
  final double radius;

  /// Bloque circular (avatares,iconos).
  final bool circular;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = theme.colorScheme.surfaceContainerHighest;
    final highlight = theme.colorScheme.surface;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeInOut,
      builder: (context, value, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (bounds) => LinearGradient(
          begin: Alignment(-1.6 + 3.2 * value, 0),
          end: Alignment(-0.6 + 3.2 * value, 0),
          colors: [base, highlight, base],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(bounds),
        child: child,
      ),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: base,
          shape: circular ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circular ? null : BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

/// Fila tipo movimiento: avatar + título + subtítulo.
class SkeletonListTile extends StatelessWidget {
  const SkeletonListTile({super.key, this.hasSubtitle = true});

  final bool hasSubtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const SkeletonBox(width: 40, height: 40, circular: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SkeletonBox(width: 150, height: 14),
                if (hasSubtitle) ...[
                  const SizedBox(height: 8),
                  const SkeletonBox(width: 90, height: 12),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          const SkeletonBox(width: 62, height: 16),
        ],
      ),
    );
  }
}

/// Tarjeta de resumen (ingresos, gastos y balance).
class SkeletonSummaryCard extends StatelessWidget {
  const SkeletonSummaryCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 56, height: 12),
                      SizedBox(height: 10),
                      SkeletonBox(width: 72, height: 20),
                    ],
                  ),
                ),
                if (i < 2) const SizedBox(width: 12),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de contenido genérica (deudas, presupuestos, estadísticas).
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key, this.lines = 2});

  final int lines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SkeletonBox(width: 140, height: 16),
              for (var i = 0; i < lines; i++) ...[
                const SizedBox(height: 12),
                SkeletonBox(width: i.isEven ? 200 : 120, height: 12),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Lista de esqueletos (movimientos, categorías, presupuestos...).
///
/// Es una lista desplazable: así nunca desborda el espacio disponible,
/// aunque haya muchos elementos.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 5, this.hasSubtitle = true});

  final int count;
  final bool hasSubtitle;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: count,
      itemBuilder: (context, index) =>
          SkeletonListTile(hasSubtitle: hasSubtitle),
    );
  }
}

/// Fila de chips (categorías de un movimiento).
class SkeletonChips extends StatelessWidget {
  const SkeletonChips({super.key, this.count = 4});

  final int count;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: count,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) => const SkeletonBox(
          width: 96,
          height: 32,
          radius: 18,
        ),
      ),
    );
  }
}
