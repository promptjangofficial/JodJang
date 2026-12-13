import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'parrot_stage.dart';
import 'pictures.dart';

/// Lids, so wallets can be told apart at a glance.
const jarLids = [Dye.coral, Dye.blue, Dye.leaf, Dye.orange, Dye.pink, Dye.sky];

/// A wallet as a glass jar of coins. The coins rise and fall with the
/// balance; a coin that the parrot brings drops in first.
class Jar extends StatefulWidget {
  const Jar({
    super.key,
    required this.level,
    required this.lid,
    this.picture,
    this.id,
    this.width = 54,
    this.glass,
  });

  /// How full it is, from 0 to 1.
  final double level;
  final Color lid;

  /// What kind of wallet it is, from the pictures.
  final String? picture;

  /// The wallet, when the parrot should be able to visit this jar.
  final String? id;
  final double width;
  final Color? glass;

  static const double shape = 1.36;

  @override
  State<Jar> createState() => _JarState();
}

class _JarState extends State<Jar> with TickerProviderStateMixin {
  late final _level = AnimationController(
    vsync: this,
    value: widget.level.clamp(0, 1),
    duration: Motion.long,
  );
  late final _drop = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 420),
  );
  ParrotStage? _stage;
  JarSpot? _spot;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stage = ParrotStage.maybeOf(context);
    if (stage == _stage) return;
    _leave();
    _stage = stage;
    if (widget.id case final id?) {
      stage?.jars[id] = _spot = JarSpot(context, _visited);
    }
  }

  void _leave() {
    final id = widget.id;
    if (id != null && _stage?.jars[id] == _spot) _stage?.jars.remove(id);
  }

  @override
  void didUpdateWidget(Jar old) {
    super.didUpdateWidget(old);
    // While the parrot is on its way, the jar waits for it.
    if (_stage?.waiting.contains(widget.id) != true) _settle();
  }

  void _settle() {
    final level = widget.level.clamp(0.0, 1.0);
    if (level == _level.value || _level.isAnimating && level == _aim) return;
    _aim = level;
    if (MediaQuery.disableAnimationsOf(context)) {
      _level.value = level;
    } else {
      _level.animateTo(level, curve: Motion.curve);
    }
  }

  double? _aim;

  /// The parrot is here: a coin falls in or is taken out.
  void _visited({required bool bringsCoin}) {
    if (!mounted) return;
    if (bringsCoin && !MediaQuery.disableAnimationsOf(context)) {
      _drop.forward(from: 0);
    }
    _settle();
  }

  @override
  void dispose() {
    _leave();
    _level.dispose();
    _drop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = widget.width * Jar.shape;
    final c = context.colors;
    return RepaintBoundary(
      child: SizedBox(
        width: widget.width,
        height: height,
        child: CustomPaint(
          painter: _JarPainter(
            level: _level,
            drop: _drop,
            lid: widget.lid,
            glass:
                widget.glass ?? (c.dark ? SkyColors.night.glass : Dye.paleSky),
            rim: c.dark ? c.border : Dye.slate.withValues(alpha: 0.28),
          ),
          child: widget.picture == null
              ? null
              : Align(
                  alignment: const Alignment(0, 0.42),
                  child: Container(
                    width: widget.width * 0.52,
                    height: widget.width * 0.52,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Dye.white,
                    ),
                    child: Art(widget.picture!, size: widget.width * 0.38),
                  ),
                ),
        ),
      ),
    );
  }
}

class _JarPainter extends CustomPainter {
  _JarPainter({
    required this.level,
    required this.drop,
    required this.lid,
    required this.glass,
    required this.rim,
  }) : super(repaint: Listenable.merge([level, drop]));

  final Animation<double> level;
  final Animation<double> drop;
  final Color lid;
  final Color glass;
  final Color rim;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final body = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.04, h * 0.15, w * 0.92, h * 0.85),
      topLeft: Radius.circular(w * 0.26),
      topRight: Radius.circular(w * 0.26),
      bottomLeft: Radius.circular(w * 0.2),
      bottomRight: Radius.circular(w * 0.2),
    );
    canvas.drawRRect(body, Paint()..color = glass.withValues(alpha: 0.62));

    final l = level.value;
    final falling = drop.value;
    if (l > 0 || falling < 1) {
      canvas
        ..save()
        ..clipRRect(body.deflate(w * 0.05));
      final bottom = body.bottom;
      // Never quite to the lid, so the coins on top can be seen.
      final top = bottom - (h * 0.1 + body.height * 0.72 * l) * (l > 0 ? 1 : 0);
      if (l > 0) {
        canvas.drawRect(
          Rect.fromLTRB(0, top, w, bottom),
          Paint()..color = Dye.yellow,
        );
        // Coins lying on top, and the edges of those below.
        final coin = Paint()..color = Dye.yellow;
        final edge = Paint()..color = Dye.orange;
        for (final (x, dy, r) in const [
          (0.2, 0.01, 0.15),
          (0.8, 0.0, 0.15),
          (0.5, -0.02, 0.17),
        ]) {
          final at = Offset(w * x, top + h * dy);
          canvas
            ..drawOval(
              Rect.fromCenter(
                center: at + Offset(0, h * 0.025),
                width: w * r * 2,
                height: w * r * 0.95,
              ),
              edge,
            )
            ..drawOval(
              Rect.fromCenter(
                center: at,
                width: w * r * 2,
                height: w * r * 0.95,
              ),
              coin,
            );
        }
        final line = Paint()
          ..color = Dye.orange
          ..strokeWidth = w * 0.035
          ..strokeCap = StrokeCap.round;
        for (
          var y = top + h * 0.13, i = 0;
          y < bottom - h * 0.06;
          y += h * 0.085, i++
        ) {
          final shift = i.isEven ? 0.0 : w * 0.14;
          for (final x in const [0.16, 0.5, 0.84]) {
            canvas.drawLine(
              Offset(w * x - w * 0.07 + shift, y),
              Offset(w * x + w * 0.07 + shift, y),
              line,
            );
          }
        }
      }
      if (falling < 1) {
        // Falls faster and faster, and is gone among the others.
        final from = h * 0.05;
        final y = from + (top - from) * Curves.easeIn.transform(falling);
        final at = Offset(w / 2, y);
        canvas
          ..drawCircle(at, w * 0.15, Paint()..color = Dye.orange)
          ..drawCircle(at, w * 0.105, Paint()..color = Dye.yellow);
      }
      canvas.restore();
    }

    canvas
      ..drawRRect(
        body.deflate(w * 0.015),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.5, w * 0.035)
          ..color = rim,
      )
      // A flat glint on the glass.
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.14, h * 0.3, w * 0.065, h * 0.22),
          Radius.circular(w * 0.04),
        ),
        Paint()..color = Dye.white.withValues(alpha: 0.85),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.13, h * 0.03, w * 0.74, h * 0.135),
          Radius.circular(w * 0.07),
        ),
        Paint()..color = lid,
      );
  }

  @override
  bool shouldRepaint(_JarPainter old) =>
      old.lid != lid || old.glass != glass || old.rim != rim;
}
