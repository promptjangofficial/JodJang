import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'effects.dart';

/// Polished stone floating over content: lit from the top left, with a bright
/// edge that fades. Use it for at most one thing on screen at a time, and
/// never inside a scrolling list, because the blur is redrawn every frame.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.radius = 28});

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final full = Effects.of(context);
    final shape = BorderRadius.circular(radius);
    final body = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        color: c.raised.withValues(alpha: full ? 0.62 : 0.97),
      ),
      child: CustomPaint(
        foregroundPainter: LitEdge(light: c.light, radius: radius),
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
    return ClipRRect(
      borderRadius: shape,
      child: full
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: body,
            )
          : body,
    );
  }
}

/// A one pixel edge that catches light at the top left.
class LitEdge extends CustomPainter {
  const LitEdge({required this.light, required this.radius});

  final Color light;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(0.5), Radius.circular(radius)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            light.withValues(alpha: 0.34),
            light.withValues(alpha: 0.06),
            light.withValues(alpha: 0.12),
          ],
          stops: const [0, 0.6, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(LitEdge old) => old.light != light || old.radius != radius;
}
