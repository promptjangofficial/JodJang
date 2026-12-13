import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../art/pictures.dart';
import '../theme/tokens.dart';

class WheelAction {
  const WheelAction({
    required this.picture,
    required this.label,
    required this.onChosen,
  });

  final String picture;

  /// One short word. It has to fit inside a slice.
  final String label;
  final VoidCallback onChosen;
}

/// The + button. A tap runs [onTap]. Holding it opens a half wheel of
/// shortcuts: slide to one and let go, or let go first and tap one.
class WheelButton extends StatefulWidget {
  const WheelButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.actions,
    required this.direction,
  });

  final String label;
  final VoidCallback onTap;
  final List<WheelAction> actions;

  /// Where the wheel opens: [AxisDirection.up] or [AxisDirection.right].
  final AxisDirection direction;

  static const double size = 60;

  @override
  State<WheelButton> createState() => _WheelButtonState();
}

/// Something that opens a whole wheel around the finger when it is held, with
/// what can be done with it. Works like the one of the + button.
class WheelHold extends StatefulWidget {
  const WheelHold({
    super.key,
    required this.title,
    required this.picture,
    required this.actions,
    required this.child,
  });

  /// What the wheel is about. Shown above it, with [picture] in its middle.
  final String title;
  final String picture;
  final List<WheelAction> actions;
  final Widget child;

  @override
  State<WheelHold> createState() => _WheelHoldState();
}

class _WheelHoldState extends _WheelState<WheelHold> {
  @override
  List<WheelAction> get actions => widget.actions;

  @override
  double get _outer =>
      math.min(146, MediaQuery.sizeOf(context).shortestSide / 2 - Space.s);

  /// The first slice points straight up.
  @override
  double get _from => -math.pi / 2 - math.pi / actions.length;

  @override
  double get _sweep => 2 * math.pi;

  @override
  Widget get _middle => Container(
    width: WheelButton.size,
    height: WheelButton.size,
    alignment: Alignment.center,
    decoration: BoxDecoration(shape: BoxShape.circle, color: context.colors.bg),
    child: Art(widget.picture, size: 36),
  );

  @override
  String? get _title => widget.title;

  /// Where the finger is, as far as the wheel fits on the screen there.
  Offset _placeFor(Offset finger) {
    final screen = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final room = _outer + Space.s;
    double fit(double at, double from, double to) =>
        from > to ? (from + to) / 2 : at.clamp(from, to);
    return Offset(
      fit(finger.dx, room, screen.width - room),
      fit(
        finger.dy,
        room + safe.top + _WheelState._titleSpace,
        screen.height - room - safe.bottom,
      ),
    );
  }

  Offset? _held;

  @override
  Widget build(BuildContext context) => _portalAround(
    Semantics(
      onLongPress: () {
        final box = context.findRenderObject()! as RenderBox;
        _show(_placeFor(box.localToGlobal(box.size.center(Offset.zero))));
      },
      child: GestureDetector(
        excludeFromSemantics: true,
        onLongPressStart: (d) {
          _held = d.globalPosition;
          _show(_placeFor(d.globalPosition));
        },
        // The finger may be on a slice already when the wheel has to move in
        // from the edge, so it counts only once it goes somewhere.
        onLongPressMoveUpdate: (d) {
          if (_held case final held?
              when (d.globalPosition - held).distance < 18) {
            return;
          }
          _held = null;
          _slide(d.globalPosition);
        },
        onLongPressEnd: (_) => _let(),
        child: widget.child,
      ),
    ),
  );
}

/// A wheel over the page: opening, choosing and closing it.
abstract class _WheelState<T extends StatefulWidget> extends State<T>
    with SingleTickerProviderStateMixin<T> {
  List<WheelAction> get actions;

  double get _outer;

  /// Where the slices begin, going clockwise, and how far they go.
  double get _from;
  double get _sweep;

  /// What stays in the middle.
  Widget get _middle;

  String? get _title => null;

  static const double _titleSpace = 44;

  final _portal = OverlayPortalController();
  late final _open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    reverseDuration: const Duration(milliseconds: 130),
  );
  final _chosen = ValueNotifier<int?>(null);
  Offset _centre = Offset.zero;
  bool _shown = false;

  static const double _inner = 44;

  Size? _screen;

  /// The wheel is placed where the button was, so it closes when the screen
  /// turns.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final screen = MediaQuery.sizeOf(context);
    if (_screen != null && _screen != screen && _shown) {
      _shown = false;
      _open.value = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_shown) _portal.hide();
      });
    }
    _screen = screen;
  }

  @override
  void dispose() {
    _open.dispose();
    _chosen.dispose();
    super.dispose();
  }

  void _show(Offset centre) {
    _centre = centre;
    _chosen.value = null;
    HapticFeedback.mediumImpact();
    setState(() => _shown = true);
    _portal.show();
    _open.forward(from: MediaQuery.disableAnimationsOf(context) ? 1 : 0);
  }

  Future<void> _hide() async {
    if (!_shown) return;
    setState(() => _shown = false);
    await _open.reverse();
    if (mounted && !_shown) _portal.hide();
  }

  int? _actionAt(Offset global) {
    final d = global - _centre;
    if (d.distance < _inner) return null;
    final angle = (d.direction - _from) % (2 * math.pi);
    if (angle > _sweep) return null;
    return math.min(angle ~/ (_sweep / actions.length), actions.length - 1);
  }

  void _slide(Offset global) {
    final i = _actionAt(global);
    if (i == _chosen.value) return;
    _chosen.value = i;
    if (i != null) HapticFeedback.selectionClick();
  }

  void _run(int i) {
    if (!_shown) return;
    _hide();
    actions[i].onChosen();
  }

  /// The finger went up.
  void _let() {
    if (_chosen.value case final i?) _run(i);
  }

  Widget _portalAround(Widget child) => PopScope(
    canPop: !_shown,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _hide();
    },
    child: OverlayPortal(
      controller: _portal,
      overlayChildBuilder: _wheel,
      child: child,
    ),
  );

  Widget _wheel(BuildContext context) {
    final c = context.colors;
    final n = actions.length;
    final slice = _sweep / n;
    final middle = (_inner + _outer) / 2 + 8;
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final away = (d.globalPosition - _centre).distance > _outer;
          final i = away ? null : _actionAt(d.globalPosition);
          i == null ? _hide() : _run(i);
        },
        child: AnimatedBuilder(
          animation: Listenable.merge([_open, _chosen]),
          builder: (context, _) {
            final t = Motion.curve.transform(_open.value);
            return ColoredBox(
              color: AppColors.night.bg.withValues(alpha: 0.55 * t),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _WheelPainter(
                        centre: _centre,
                        inner: _inner,
                        outer: _inner + (_outer - _inner) * t,
                        from: _from,
                        sweep: _sweep,
                        slices: n,
                        chosen: _chosen.value,
                        opacity: t,
                        colors: c,
                      ),
                    ),
                  ),
                  for (final (i, action) in actions.indexed)
                    _label(
                      context,
                      action,
                      _centre +
                          Offset.fromDirection(
                            _from + slice * (i + 0.5),
                            middle * (0.6 + 0.4 * t),
                          ),
                      chosen: _chosen.value == i,
                      opacity: t,
                    ),
                  // The button again, above the dimmed page.
                  Positioned(
                    left: _centre.dx - WheelButton.size / 2,
                    top: _centre.dy - WheelButton.size / 2,
                    child: _middle,
                  ),
                  if (_title case final title?)
                    Positioned(
                      left: _centre.dx - _outer,
                      width: _outer * 2,
                      top: _centre.dy - _outer - _titleSpace,
                      child: Opacity(
                        opacity: t,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.m,
                              vertical: Space.xs,
                            ),
                            decoration: ShapeDecoration(
                              shape: const StadiumBorder(),
                              color: c.surface,
                            ),
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: TextScaler.noScaling,
                              style: context.type.titleMedium,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _label(
    BuildContext context,
    WheelAction action,
    Offset at, {
    required bool chosen,
    required double opacity,
  }) {
    final c = context.colors;
    final color = (chosen ? c.onCoral : c.text).withValues(alpha: opacity);
    const width = 66.0;
    const height = 58.0;
    return Positioned(
      left: at.dx - width / 2,
      top: at.dy - height / 2,
      width: width,
      height: height,
      child: Semantics(
        button: true,
        label: action.label,
        onTap: () => _run(actions.indexOf(action)),
        excludeSemantics: true,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Opacity(
              opacity: opacity,
              child: AnimatedScale(
                scale: chosen ? 1.16 : 1,
                duration: Motion.quick,
                curve: Motion.curve,
                child: Art(action.picture, size: 32),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                action.label,
                textScaler: TextScaler.noScaling,
                style: context.type.labelMedium!.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WheelButtonState extends _WheelState<WheelButton> {
  @override
  List<WheelAction> get actions => widget.actions;

  @override
  double get _outer =>
      math.min(176, MediaQuery.sizeOf(context).shortestSide / 2 - Space.s);

  /// A half circle.
  @override
  double get _from =>
      widget.direction == AxisDirection.up ? math.pi : -math.pi / 2;

  @override
  double get _sweep => math.pi;

  @override
  Widget get _middle => _Button(turned: _shown);

  void _showHere() {
    final box = context.findRenderObject()! as RenderBox;
    _show(box.localToGlobal(box.size.center(Offset.zero)));
  }

  @override
  Widget build(BuildContext context) => _portalAround(
    Semantics(
      button: true,
      label: widget.label,
      onTap: widget.onTap,
      onLongPress: _showHere,
      excludeSemantics: true,
      child: RawGestureDetector(
        gestures: {
          TapGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                TapGestureRecognizer.new,
                (r) => r.onTap = widget.onTap,
              ),
          LongPressGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                () => LongPressGestureRecognizer(
                  duration: const Duration(milliseconds: 260),
                ),
                (r) => r
                  ..onLongPressStart = ((_) => _showHere())
                  ..onLongPressMoveUpdate = ((d) => _slide(d.globalPosition))
                  ..onLongPressEnd = ((_) => _let()),
              ),
        },
        child: _Button(turned: _shown),
      ),
    ),
  );
}

/// The coral circle: a plus, or a cross while the wheel is open.
class _Button extends StatelessWidget {
  const _Button({required this.turned});

  final bool turned;

  @override
  Widget build(BuildContext context) => Container(
    width: WheelButton.size,
    height: WheelButton.size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: context.colors.coral,
    ),
    child: AnimatedRotation(
      turns: turned ? 0.125 : 0,
      duration: Motion.quick,
      child: Icon(Icons.add_rounded, size: 34, color: context.colors.onCoral),
    ),
  );
}

class _WheelPainter extends CustomPainter {
  const _WheelPainter({
    required this.centre,
    required this.inner,
    required this.outer,
    required this.from,
    required this.sweep,
    required this.slices,
    required this.chosen,
    required this.opacity,
    required this.colors,
  });

  final Offset centre;
  final double inner;
  final double outer;
  final double from;
  final double sweep;
  final int slices;
  final int? chosen;
  final double opacity;
  final AppColors colors;

  Path _ring(double start, double sweep) => Path()
    ..arcTo(Rect.fromCircle(center: centre, radius: outer), start, sweep, true)
    ..arcTo(
      Rect.fromCircle(center: centre, radius: inner),
      start + sweep,
      -sweep,
      false,
    )
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = colors.surface.withValues(alpha: opacity);
    if (sweep < 2 * math.pi) {
      canvas.drawPath(_ring(from, sweep), fill);
    } else {
      // Closed in the middle, so that nothing shows through.
      canvas.drawCircle(centre, outer, fill);
    }
    if (chosen case final i?) {
      final slice = sweep / slices;
      canvas.drawPath(
        _ring(from + slice * i, slice),
        Paint()..color = colors.coral.withValues(alpha: opacity),
      );
    }
  }

  @override
  bool shouldRepaint(_WheelPainter old) =>
      old.chosen != chosen ||
      old.opacity != opacity ||
      old.centre != centre ||
      old.outer != outer;
}
