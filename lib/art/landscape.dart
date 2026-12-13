import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'drawing.dart';

enum DayPart {
  morning(SkyColors.morning),
  day(SkyColors.day),
  evening(SkyColors.evening),
  night(SkyColors.night);

  const DayPart(this.colors);

  final SkyColors colors;

  static DayPart at(int hour) => switch (hour) {
    >= 5 && < 10 => morning,
    >= 10 && < 16 => day,
    >= 16 && < 19 => evening,
    _ => night,
  };
}

/// Hills, sugar palms and a chedi under the sky of this hour. Drawn once; the
/// light in the sky rises when it first appears.
class Landscape extends StatelessWidget {
  const Landscape({super.key, required this.part, required this.rise});

  final DayPart part;

  /// From 0, the sun or moon still low, to 1.
  final Animation<double> rise;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _LandscapePainter(part, rise),
      size: Size.infinite,
    ),
  );
}

class _LandscapePainter extends CustomPainter {
  _LandscapePainter(this.part, this.rise) : super(repaint: rise);

  final DayPart part;
  final Animation<double> rise;

  static Paint _p(Color c) => Paint()..color = c;

  @override
  void paint(Canvas canvas, Size size) {
    final c = part.colors;
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Offset.zero & size, _p(c.sky));

    if (part == DayPart.night) {
      final star = _p(Dye.cream);
      for (final (x, y, r) in const [
        (0.07, 0.40, 1.3),
        (0.2, 0.5, 1.8),
        (0.34, 0.44, 1.2),
        (0.46, 0.36, 1.7),
        (0.55, 0.12, 1.3),
        (0.64, 0.3, 1.2),
        (0.72, 0.08, 1.8),
        (0.93, 0.36, 1.5),
      ]) {
        canvas.drawCircle(Offset(w * x, h * y), r, star);
      }
    }

    // The sun or the moon.
    final t = rise.value;
    final high = switch (part) {
      DayPart.day => 0.14,
      DayPart.night => 0.15,
      DayPart.morning => 0.4,
      DayPart.evening => 0.45,
    };
    final at = Offset(
      part == DayPart.morning || part == DayPart.evening ? w * 0.36 : w - 52,
      h * (0.72 + (high - 0.72) * t),
    );
    if (part == DayPart.night) {
      canvas
        ..drawCircle(at, 20, _p(Dye.yellow))
        ..drawCircle(at + const Offset(-9, -5), 17, _p(c.sky));
    } else {
      canvas
        ..drawCircle(at, 34, _p(Dye.yellow.withValues(alpha: 0.35)))
        ..drawCircle(at, 24, _p(part == DayPart.day ? Dye.yellow : Dye.orange));
    }

    void cloud(double x, double y, double s) {
      final paint = _p(c.cloud);
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, 62 * s, 16 * s),
            Radius.circular(8 * s),
          ),
          paint,
        )
        ..drawCircle(Offset(x + 22 * s, y + 3 * s), 12 * s, paint)
        ..drawCircle(Offset(x + 38 * s, y + 5 * s), 9 * s, paint);
    }

    cloud(w * 0.27 + 8 * t, h * 0.43, 0.8);
    cloud(w * 0.5 - 8 * t, h * 0.33, 0.6);

    // Far hills with a chedi between them.
    final chedi = Offset(w * 0.2, h * 0.64);
    final far = Path()
      ..moveTo(0, h * 0.62)
      ..cubicTo(w * 0.12, h * 0.52, w * 0.26, h * 0.56, w * 0.38, h * 0.63)
      ..cubicTo(w * 0.52, h * 0.51, w * 0.72, h * 0.5, w, h * 0.64)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas
      ..save()
      ..translate(chedi.dx, chedi.dy - 64)
      ..drawPath(_chedi, _p(Color.lerp(c.far, Dye.cream, 0.55)!))
      ..drawPath(_chediSpire, _p(Dye.yellow))
      ..restore()
      ..drawPath(far, _p(c.far));

    _palm(canvas, Offset(w * 0.07, h * 0.8), 58, c);
    _palm(canvas, Offset(w * 0.15, h * 0.8), 42, c);
    if (w > 480) {
      _palm(canvas, Offset(w * 0.52, h * 0.78), 46, c);
      _palm(canvas, Offset(w * 0.565, h * 0.78), 60, c);
    }

    final near = Path()
      ..moveTo(0, h * 0.74)
      ..cubicTo(w * 0.3, h * 0.66, w * 0.5, h * 0.79, w * 0.72, h * 0.74)
      ..cubicTo(w * 0.84, h * 0.71, w * 0.92, h * 0.7, w, h * 0.72)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(near, _p(c.near));
  }

  static final _chedi = parsePath(
    'M-15 64V50H-11C-11 34 -5 33 -3 24H3C5 33 11 34 11 50H15V64Z',
  );
  static final _chediSpire = parsePath('M-3 24L0 0L3 24Z');

  /// A sugar palm: a bare trunk and a round head of stiff leaves.
  void _palm(Canvas canvas, Offset foot, double height, SkyColors c) {
    final top = foot - Offset(0, height);
    final leaf = _p(part == DayPart.night ? Dye.leafDeep : Dye.leaf);
    canvas.drawLine(
      foot,
      top,
      Paint()
        ..color = Dye.woodDeep
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas
      ..drawCircle(top, 11, leaf)
      ..drawCircle(top + const Offset(-8, 4), 7, leaf)
      ..drawCircle(top + const Offset(8, 4), 7, leaf)
      ..drawCircle(top + const Offset(0, 3), 4.5, _p(Dye.leafDeep));
  }

  @override
  bool shouldRepaint(_LandscapePainter old) => old.part != part;
}
