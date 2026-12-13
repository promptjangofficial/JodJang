import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'effects.dart';

/// How bright each band of the stone is, from the bottom up. Real onyx
/// alternates pale and dark layers.
const _bandLight = [0.88, 0.20, 0.50, 0.03, 0.32, 0.10];

double strataLight(int index) => _bandLight[index % _bandLight.length];

/// The banded face of the onyx: one band per share, as thick as that share.
/// Light passes over it once when it first appears.
class Strata extends StatefulWidget {
  const Strata({super.key, required this.shares});

  /// Sizes relative to each other, largest first. Zero and negative sizes get
  /// no band. Empty draws the plain, uncut stone.
  final List<double> shares;

  @override
  State<Strata> createState() => _StrataState();
}

class _StrataState extends State<Strata> with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(vsync: this, duration: Motion.sweep);
  late final _light = CurvedAnimation(
    parent: _sweep,
    curve: Curves.easeInOutCubic,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Effects.motionOf(context)) {
      _sweep.forward();
    } else {
      _sweep.value = 1;
    }
  }

  @override
  void dispose() {
    _light.dispose();
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _StrataPainter(
        shares: widget.shares,
        light: context.colors.light,
        ground: context.colors.ground,
        sweep: _light,
      ),
      size: Size.infinite,
    ),
  );
}

class _StrataPainter extends CustomPainter {
  _StrataPainter({
    required this.shares,
    required this.light,
    required this.ground,
    required this.sweep,
  }) : super(repaint: sweep);

  final List<double> shares;
  final Color light;
  final Color ground;
  final Animation<double> sweep;

  /// Thin bands stay visible, so every wallet can be seen.
  static const _thinnest = 0.05;

  List<double> get _thickness {
    final sizes = [
      for (final s in shares.take(_bandLight.length))
        if (s > 0) s,
    ];
    if (sizes.isEmpty) return const [];
    final total = sizes.reduce((a, b) => a + b);
    final raised = [for (final s in sizes) math.max(s / total, _thinnest)];
    final sum = raised.reduce((a, b) => a + b);
    return [for (final r in raised) r / sum];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // The bands rise a little to the right and bend like real layers. Higher
    // bands bend more.
    double edgeY(double x, double depth) {
      final u = x / size.width;
      final bend =
          math.sin(u * math.pi * 1.35 + 0.5) * 0.10 +
          math.sin(u * math.pi * 3.1 + depth * 2.2) * 0.022;
      final top = size.height * (0.17 + bend - u * 0.07);
      return top + (size.height - top) * depth;
    }

    Path edge(double depth) {
      final path = Path()..moveTo(0, edgeY(0, depth));
      const steps = 40;
      for (var i = 1; i <= steps; i++) {
        final x = size.width * i / steps;
        path.lineTo(x, edgeY(x, depth));
      }
      return path;
    }

    Shader lit(double strength) => LinearGradient(
      begin: Alignment.topLeft,
      end: const Alignment(1, 0.5),
      colors: [
        light.withValues(alpha: strength),
        light.withValues(alpha: strength * 0.62),
        light.withValues(alpha: strength * 0.10),
      ],
      stops: const [0, 0.36, 1],
    ).createShader(rect);

    final bands = _thickness;
    final depths = <double>[];
    for (final band in bands) {
      depths.add(math.max((depths.lastOrNull ?? 1) - band, 0));
    }
    // From the top band down. Each band is cut out of the ones above it
    // before it is filled, so pale bands do not shine through dark ones.
    for (var i = bands.length - 1; i >= 0; i--) {
      final top = edge(depths[i]);
      final face = Path.from(top)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(face, Paint()..color = ground);
      canvas.drawPath(face, Paint()..shader = lit(strataLight(i)));
      canvas.drawPath(
        top,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..shader = lit(math.min(1, strataLight(i) + 0.3)),
      );
    }
    if (bands.isEmpty) {
      for (var i = 0; i < 4; i++) {
        canvas.drawPath(
          edge(i * 0.25),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..shader = lit(0.34 - i * 0.07),
        );
      }
    }

    final t = sweep.value;
    if (t > 0 && t < 1) {
      final x = -0.6 + t * 2.6;
      final stone = Path.from(edge(0))
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
        stone,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment(x * 2 - 1.5, -0.4),
            end: Alignment(x * 2 - 0.5, 0.4),
            colors: [
              light.withValues(alpha: 0),
              light.withValues(alpha: 0.30),
              light.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_StrataPainter old) =>
      old.light != light || old.ground != ground || old.shares != shares;
}
