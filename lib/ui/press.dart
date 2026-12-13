import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'effects.dart';

/// How a control answers a touch, as on promptjang.com.
enum PressStyle {
  /// Squeezes, swells and lets go of a coral ring. For doing something here.
  pop,

  /// A few short pen lines beside its edge. For going somewhere.
  marks,

  /// Coral runs through it like a drop of water. For switching something.
  wave,
}

/// Anything that can be tapped: a flat shape in one colour that answers in
/// one of three ways. Changes of colour are eased.
class Press extends StatefulWidget {
  const Press({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.onDown,
    this.style = PressStyle.pop,
    this.answers = true,
    this.color,
    this.border,
    this.radius = Corner.m,
    this.selected,
    this.label,
  });

  final Widget child;

  /// Null switches it off.
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onDown;
  final PressStyle style;

  /// False only gives way under the finger.
  final bool answers;
  final Color? color;
  final Color? border;
  final double radius;

  /// For choices: whether this one is chosen.
  final bool? selected;

  /// Read out instead of the content.
  final String? label;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> with TickerProviderStateMixin {
  AnimationController? _answer;
  bool _down = false;
  Offset _at = Offset.zero;
  double _width = 100;
  List<_Tick> _ticks = const [];

  static final _random = math.Random();

  @override
  void dispose() {
    _answer?.dispose();
    super.dispose();
  }

  void _tap() {
    if (widget.answers && Effects.motionOf(context)) {
      final size = context.size ?? Size.zero;
      _width = size.width;
      if (widget.style == PressStyle.marks) {
        _ticks = _pickTicks(size, widget.radius);
      }
      // Made when first needed: a page has many controls, few are touched.
      (_answer ??= AnimationController(vsync: this)
          ..addStatusListener((s) {
            if (s.isCompleted && mounted) setState(() {});
          }))
        ..duration = switch (widget.style) {
          PressStyle.pop => const Duration(milliseconds: 620),
          PressStyle.marks => const Duration(milliseconds: 460),
          PressStyle.wave => const Duration(milliseconds: 720),
        }
        ..forward(from: 0);
      setState(() {});
    }
    widget.onTap?.call();
  }

  void _hold(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  /// One to four short lines at one place on the edge, or sometimes two,
  /// never the same twice.
  static List<_Tick> _pickTicks(Size size, double radius) {
    final inset = math.min(radius, size.shortestSide / 2) * 0.29;
    final spots = [
      (Offset(inset, inset), 225.0),
      (Offset(size.width / 2, 0), 270.0),
      (Offset(size.width - inset, inset), 315.0),
      (Offset(inset, size.height - inset), 135.0),
      (Offset(size.width / 2, size.height), 90.0),
      (Offset(size.width - inset, size.height - inset), 45.0),
    ]..shuffle(_random);
    double between(double a, double b) => a + _random.nextDouble() * (b - a);
    return [
      for (final (at, toward) in spots.take(_random.nextDouble() < 0.4 ? 2 : 1))
        () {
          final count = const [1, 2, 2, 3, 3, 4][_random.nextInt(6)];
          final lean = toward + between(-12, 12);
          final near = between(6, 8);
          return [
            for (var i = 0; i < count; i++)
              () {
                final turn =
                    (lean + (i - (count - 1) / 2) * 24 + between(-4, 4)) *
                    math.pi /
                    180;
                return _Tick(
                  at + Offset.fromDirection(turn, near),
                  at + Offset.fromDirection(turn, near + between(4, 9)),
                  i * 0.06,
                );
              }(),
          ];
        }(),
    ].expand((t) => t).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final on = widget.onTap != null;
    final answer = _answer;
    final radius = BorderRadius.circular(widget.radius);
    final answering = answer != null && answer.isAnimating;

    final ring = answering && widget.style == PressStyle.pop;

    // The same widgets whether it is answering or not, so that nothing inside
    // loses its place.
    final shape = CustomPaint(
      foregroundPainter: ring
          ? _RingPainter(answer, c.coral, widget.radius)
          : answering && widget.style == PressStyle.marks
          ? _TicksPainter(answer, c.coral, _ticks)
          : null,
      child: AnimatedBuilder(
        animation: answer ?? kAlwaysCompleteAnimation,
        builder: (_, child) => Transform.scale(
          scale: ring ? _popScale(answer.value) : 1,
          child: child,
        ),
        child: AnimatedContainer(
          duration: Effects.span(context, Motion.quick),
          curve: Motion.curve,
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: radius,
            border: widget.border == null
                ? null
                : Border.all(color: widget.border!, width: 2.5),
          ),
          child: CustomPaint(
            painter: answering && widget.style == PressStyle.wave
                ? _WavePainter(answer, _at, c.coral, widget.radius)
                : null,
            child: widget.child,
          ),
        ),
      ),
    );
    return Semantics(
      // Never read out as one with what is around it.
      container: true,
      button: true,
      enabled: on,
      selected: widget.selected,
      label: widget.label,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      excludeSemantics: widget.label != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: on
            ? (d) {
                _at = d.localPosition;
                _hold(true);
                widget.onDown?.call();
              }
            : null,
        onTapCancel: on ? () => _hold(false) : null,
        onTapUp: on ? (_) => _hold(false) : null,
        onTap: on ? _tap : null,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _down ? 0.965 : 1,
          duration: Effects.span(context, const Duration(milliseconds: 90)),
          child: shape,
        ),
      ),
    );
  }

  /// Squeezed, then a little too big, then at rest.
  double _popScale(double t) {
    final big = math.min(1.12, 1 + 10 / math.max(1, _width));
    const ease = Curves.easeOut;
    if (t < 0.32) return 0.94 + (big - 0.94) * ease.transform(t / 0.32);
    if (t < 0.54) {
      return big + (0.988 - big) * ease.transform((t - 0.32) / 0.22);
    }
    if (t < 0.72) return 0.988 + 0.012 * ease.transform((t - 0.54) / 0.18);
    return 1;
  }
}

class _Tick {
  const _Tick(this.from, this.to, this.delay);

  final Offset from;
  final Offset to;
  final double delay;
}

/// The ring that drifts off a popped button and fades.
class _RingPainter extends CustomPainter {
  _RingPainter(this.t, this.color, this.radius) : super(repaint: t);

  final Animation<double> t;
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final x = Motion.curve.transform(t.value);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).inflate(1 + 11 * x),
        Radius.circular(radius + 11 * x),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 - x
        ..color = color.withValues(
          alpha: t.value < 0.2 ? 1 : 1.25 * (1 - t.value),
        ),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => true;
}

class _TicksPainter extends CustomPainter {
  _TicksPainter(this.t, this.color, this.ticks) : super(repaint: t);

  final Animation<double> t;
  final Color color;
  final List<_Tick> ticks;

  @override
  void paint(Canvas canvas, Size size) {
    for (final tick in ticks) {
      final x = (t.value - tick.delay).clamp(0.0, 1.0);
      if (x == 0) continue;
      canvas.drawLine(
        tick.from,
        Offset.lerp(tick.from, tick.to, math.min(1, x / 0.2))!,
        Paint()
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(
            alpha: x < 0.3 ? 1 : ((1 - x) / 0.7).clamp(0, 1),
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_TicksPainter old) => true;
}

/// A drop that grows from the touch until it fills the shape, then opens from
/// the middle and is gone.
class _WavePainter extends CustomPainter {
  _WavePainter(this.t, this.at, this.color, this.radius) : super(repaint: t);

  final Animation<double> t;
  final Offset at;
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final reach = Offset(
      math.max(at.dx, size.width - at.dx),
      math.max(at.dy, size.height - at.dy),
    ).distance;
    final out = Motion.curve.transform((t.value / 0.55).clamp(0, 1));
    final open = Curves.easeInOut.transform(
      ((t.value - 0.38) / 0.62).clamp(0, 1),
    );
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      )
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addOval(Rect.fromCircle(center: at, radius: reach * out))
          ..addOval(Rect.fromCircle(center: at, radius: reach * open)),
        Paint()..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_WavePainter old) => true;
}
