import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';
import '../ui/amount.dart';
import 'parrot.dart';

/// Which edge of a thing the parrot holds on to.
enum PerchSide { top, right }

/// A jar the parrot can visit.
class JarSpot {
  const JarSpot(this.context, this.visit);

  final BuildContext context;

  /// Tells the jar the parrot is here, with a coin or to take one.
  final void Function({required bool bringsCoin}) visit;
}

/// Where the one parrot of the app lives, and the things it knows: places to
/// perch and jars to visit. Anything below can ask it to carry or say
/// something.
class ParrotStage {
  final jars = <String, JarSpot>{};

  /// Jars that keep their old level until the parrot has been there.
  final waiting = <String>{};
  final _perches = <_PerchState>{};
  _ParrotLayerState? _layer;

  static ParrotStage? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ParrotHome>()?.stage;

  /// Takes a coin out of one jar, puts one into another, or both. [after] is
  /// how long something still covers the jars.
  void carry({String? from, String? to, Duration after = Duration.zero}) {
    final layer = _layer;
    if (layer == null) return;
    waiting
      ..clear()
      ..addAll([?from, ?to]);
    layer._carry(from, to, after).ignore();
  }

  void say(String text) => _layer?._say(text);

  /// The page moved under the parrot.
  void moved() => _layer?._moved();

  /// The screen was touched here.
  void touched(Offset global) => _layer?._touched(global);
}

/// Hands the [ParrotStage] down.
class ParrotHome extends InheritedWidget {
  const ParrotHome({super.key, required this.stage, required super.child});

  final ParrotStage stage;

  @override
  bool updateShouldNotify(ParrotHome old) => stage != old.stage;
}

/// Something the parrot can stand on or hold on to.
class Perch extends StatefulWidget {
  const Perch({
    super.key,
    required this.child,
    this.name,
    this.size = 58,
    this.side = PerchSide.top,
    this.along = 0.5,
    this.fixed = false,
  });

  final Widget child;

  /// Known by name to [ParrotLayer.homes]. Others are places to be put down.
  final String? name;

  /// How big the parrot is here.
  final double size;
  final PerchSide side;

  /// Where on the edge it stands by itself.
  final double along;

  /// Not part of the scrolling page, so it is always in sight.
  final bool fixed;

  @override
  State<Perch> createState() => _PerchState();
}

class _PerchState extends State<Perch> {
  ParrotStage? _stage;

  /// False from the moment it is taken off the page. It is still mounted for
  /// the rest of that frame, but can no longer be asked where it is.
  bool there = true;

  @override
  void deactivate() {
    there = false;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    there = true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stage?._perches.remove(this);
    _stage = ParrotStage.maybeOf(context)?.._perches.add(this);
  }

  @override
  void dispose() {
    _stage?._perches.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Where the parrot is or goes to: on a perch, or on the side of the screen.
class _Spot {
  const _Spot(this.perch, this.along) : left = false;
  const _Spot.wall({required this.left, required this.along}) : perch = null;

  final _PerchState? perch;
  final double along;
  final bool left;

  bool get clings => perch == null || perch!.widget.side == PerchSide.right;
  double get size => perch?.widget.size ?? 74;
}

/// The parrot above everything else in its place. It stands at the first of
/// [homes] that is in sight, and can be picked up and put down anywhere.
class ParrotLayer extends StatefulWidget {
  const ParrotLayer({
    super.key,
    required this.homes,
    required this.page,
    required this.remark,
    required this.drowsy,
    this.away = false,
  });

  final List<String> homes;

  /// The part of the screen where scrolling things can be seen.
  final EdgeInsets page;

  /// Something to say when it is tapped.
  final String Function() remark;

  /// Whether it falls asleep quickly, as at night.
  final bool drowsy;

  /// Whether it is somewhere else for the moment.
  final bool away;

  @override
  State<ParrotLayer> createState() => _ParrotLayerState();
}

class _ParrotLayerState extends State<ParrotLayer>
    with TickerProviderStateMixin {
  /// Drawn at this size, then scaled to the place it is at.
  static const double _base = 112;

  late final _fly = AnimationController(vsync: this, value: 1);
  late final _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );
  final _repaint = ValueNotifier(0);
  late final _redraw = Listenable.merge([_fly, _hop, _repaint]);

  ParrotStage? _stage;

  /// Where it rests. Null while it is carrying, flying past or being held.
  _Spot? _spot;

  /// Put there by hand: it stays until that place is gone.
  bool _placed = false;

  Offset _from = Offset.zero;
  double _fromSize = 58;
  Offset Function()? _aim;
  double _aimSize = 58;
  Offset _last = Offset.zero;
  double _lastSize = 58;
  Offset? _held;

  ParrotPose _pose = ParrotPose.perched;
  bool _facesLeft = false;
  bool _coin = false;
  bool _asleep = false;
  Offset _look = Offset.zero;
  String? _says;

  /// Counts errands, so an older one gives up when a newer one starts.
  int _errand = 0;
  Timer? _quiet;
  Timer? _lookBack;
  Timer? _sleep;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  RenderBox? get _box {
    final box = context.findRenderObject() as RenderBox?;
    return box != null && box.hasSize ? box : null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stage = ParrotStage.maybeOf(context)?.._layer = this;
    // It may just be saying one.
    if (AmountsHidden.of(context)) _says = null;
    _later();
    _drowse();
  }

  @override
  void didUpdateWidget(ParrotLayer old) {
    super.didUpdateWidget(old);
    if (old.homes.join() != widget.homes.join()) _placed = false;
    _later();
  }

  @override
  void dispose() {
    if (_stage?._layer == this) _stage!._layer = null;
    _errand++;
    _quiet?.cancel();
    _lookBack?.cancel();
    _sleep?.cancel();
    _fly.dispose();
    _hop.dispose();
    _repaint.dispose();
    super.dispose();
  }

  // Places

  Rect? _rectOf(BuildContext? place) {
    final layer = _box;
    if (layer == null || place == null || !place.mounted) return null;
    final box = place.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero, ancestor: null) -
            layer.localToGlobal(Offset.zero) &
        box.size;
  }

  /// Where its feet go, or null when that place is gone or out of sight.
  Offset? _feetAt(_Spot spot) {
    final screen = _box?.size;
    if (screen == null) return null;
    final perch = spot.perch;
    if (perch == null) {
      return Offset(spot.left ? 0 : screen.width, spot.along);
    }
    if (!perch.mounted ||
        !perch.there ||
        !TickerMode.valuesOf(perch.context).enabled) {
      return null;
    }
    final rect = _rectOf(perch.context);
    if (rect == null) return null;
    final at = switch (perch.widget.side) {
      PerchSide.top => Offset(rect.left + rect.width * spot.along, rect.top),
      PerchSide.right => Offset(
        // A little inside, so it stays off the words of the page beside it.
        rect.right - 8,
        rect.top + rect.height * spot.along,
      ),
    };
    if (perch.widget.fixed) return at;
    final page = widget.page.deflateRect(Offset.zero & screen);
    final seen =
        at.dy > page.top + spot.size * 0.3 &&
        at.dy < page.bottom + 2 &&
        at.dx > page.left &&
        at.dx < page.right;
    return seen ? at : null;
  }

  _Spot? _home() {
    for (final name in widget.homes) {
      for (final perch in _stage?._perches ?? const <_PerchState>{}) {
        if (perch.widget.name != name) continue;
        final spot = _Spot(perch, perch.widget.along);
        if (_feetAt(spot) != null) return spot;
      }
    }
    return null;
  }

  // Resting

  void _later() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _check();
  });

  void _moved() {
    _repaint.value++;
    _later();
  }

  /// Goes home when the place it stands on is gone, or a better home has come
  /// into sight.
  void _check() {
    if (_held != null || _busy) return;
    final spot = _spot;
    if (spot != null && _feetAt(spot) != null) {
      if (_placed) return;
      final home = _home();
      if (home == null || home.perch == spot.perch) return;
      _rest(home);
      return;
    }
    _placed = false;
    final home = _home();
    if (home == null) return;
    if (spot == null && _last == Offset.zero) {
      setState(() {
        _spot = home;
        _facesLeft = _facing(home);
      });
      _repaint.value++;
    } else {
      _rest(home);
    }
  }

  bool get _busy => _carrying || _fly.isAnimating;
  bool _carrying = false;

  bool _facing(_Spot spot) {
    if (spot.perch == null) return spot.left;
    if (spot.clings) return true;
    final at = _feetAt(spot);
    return at != null && at.dx > (_box?.size.width ?? 0) * 0.55;
  }

  Future<void> _rest(_Spot spot) async {
    final errand = _errand;
    _spot = null;
    await _flyTo(() => _feetAt(spot) ?? _last, spot.size);
    if (!mounted) return;
    // A newer errand may be over already, without a flight of its own. Then
    // this is still where it lands, or it would flap in the air for good.
    if (errand != _errand && (_carrying || _held != null || _spot != null)) {
      return;
    }
    setState(() {
      _spot = spot;
      _facesLeft = _facing(spot);
      _pose = ParrotPose.perched;
    });
    _drowse();
    _later();
  }

  /// Flies to a place that may itself be moving.
  Future<void> _flyTo(Offset Function() aim, double size) async {
    if (!mounted) return;
    final to = aim();
    _from = _last;
    _fromSize = _lastSize;
    _aim = aim;
    _aimSize = size;
    final far = (to - _from).distance;
    setState(() {
      _wakeUp();
      _pose = far > 26 ? ParrotPose.flying : ParrotPose.flapping;
      if ((to.dx - _from.dx).abs() > 8) _facesLeft = to.dx < _from.dx;
    });
    _fly.duration = _still
        ? Duration.zero
        : Duration(milliseconds: (300 + far * 0.75).clamp(320, 820).round());
    try {
      await _fly.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }
    if (mounted) _last = aim();
  }

  // Errands

  Future<void> _carry(String? from, String? to, Duration after) async {
    final errand = ++_errand;
    _carrying = true;
    bool current() => mounted && errand == _errand;
    final stage = _stage!;

    JarSpot? seen(String? id) {
      final jar = stage.jars[id];
      final rect = _rectOf(jar?.context);
      final screen = _box?.size;
      if (rect == null || screen == null) return null;
      final page = widget.page.deflateRect(Offset.zero & screen);
      return page.contains(rect.topCenter) && page.contains(rect.center)
          ? jar
          : null;
    }

    Offset above(JarSpot jar) {
      final rect = _rectOf(jar.context);
      return rect == null ? _last : rect.topCenter - const Offset(0, 16);
    }

    void release(String? id, {bool coin = false}) {
      if (id == null) return;
      stage.waiting.remove(id);
      stage.jars[id]?.visit(bringsCoin: coin);
    }

    try {
      if (after > Duration.zero && !_still) {
        await Future<void>.delayed(after);
        if (!current()) return;
      }
      final a = seen(from);
      final b = seen(to);
      if (_still || widget.away || (a == null && b == null)) {
        release(from);
        release(to);
        _carrying = false;
        if (!_still) _hop.forward(from: 0).ignore();
        return;
      }
      _spot = null;
      _says = null;
      setState(() => _coin = from == null);
      if (a != null) {
        await _flyTo(() => above(a), 66);
        if (!current()) return;
        setState(() => _coin = true);
        HapticFeedback.lightImpact().ignore();
      }
      release(from);
      if (b != null) {
        await _flyTo(() => above(b), 66);
        if (!current()) return;
        setState(() => _coin = false);
        HapticFeedback.lightImpact().ignore();
      }
      release(to, coin: b != null);
      await Future<void>.delayed(const Duration(milliseconds: 160));
      if (!current()) return;
      _carrying = false;
      final home = _home();
      if (home != null) await _rest(home);
      if (!current()) return;
      if (_coin) {
        await Future<void>.delayed(const Duration(milliseconds: 260));
        if (current()) setState(() => _coin = false);
      }
    } finally {
      if (current()) {
        _carrying = false;
        for (final id in [...stage.waiting]) {
          release(id);
        }
        _later();
      }
    }
  }

  // Talking, looking, sleeping

  void _say(String text) {
    _wakeUp();
    setState(() {
      _says = text;
      if (_spot != null) _pose = ParrotPose.talking;
    });
    _quiet?.cancel();
    _quiet = Timer(const Duration(milliseconds: 320), () {
      if (!mounted) return;
      if (_pose == ParrotPose.talking) {
        setState(() => _pose = ParrotPose.perched);
      }
      _quiet = Timer(const Duration(milliseconds: 3800), () {
        if (mounted) setState(() => _says = null);
      });
    });
  }

  void _wakeUp() {
    _asleep = false;
    _drowse();
  }

  void _drowse() {
    _sleep?.cancel();
    _sleep = Timer(Duration(seconds: widget.drowsy ? 12 : 45), () {
      if (mounted && _spot != null && !_busy && _says == null) {
        setState(() {
          _asleep = true;
          _look = Offset.zero;
        });
      }
    });
  }

  void _touched(Offset global) {
    final box = _box;
    if (box == null || _spot == null || _held != null) return;
    final head = _last - Offset(0, _lastSize * 0.5);
    final way = box.globalToLocal(global) - head;
    final far = way.distance;
    if (far < 1) return;
    setState(() {
      _wakeUp();
      final x = _facesLeft ? -way.dx : way.dx;
      _look = Offset((x / far).clamp(-0.4, 1), way.dy / far);
    });
    _lookBack?.cancel();
    _lookBack = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _look = Offset.zero);
    });
  }

  // Being picked up

  void _pickUp(DragStartDetails d) {
    _errand++;
    _carrying = false;
    _fly.stop();
    HapticFeedback.mediumImpact().ignore();
    setState(() {
      _wakeUp();
      _held = _box!.globalToLocal(d.globalPosition);
      _spot = null;
      _says = null;
      _coin = false;
      _look = Offset.zero;
      _pose = ParrotPose.flapping;
    });
  }

  void _drag(DragUpdateDetails d) {
    final at = _box!.globalToLocal(d.globalPosition);
    if (d.delta.dx.abs() > 2) {
      final left = d.delta.dx < 0;
      if (left != _facesLeft) setState(() => _facesLeft = left);
    }
    _held = at;
    _repaint.value++;
  }

  /// Let go: it flies to the nearest thing it can hold on to.
  void _letGo() {
    final at = _held;
    final screen = _box?.size;
    if (at == null || screen == null) return;
    _held = null;
    var best = _Spot.wall(
      left: at.dx < screen.width / 2,
      along: at.dy.clamp(
        widget.page.top + 70,
        screen.height - widget.page.bottom - 40,
      ),
    );
    var near = math.min(at.dx, screen.width - at.dx);
    for (final perch in _stage?._perches ?? const <_PerchState>{}) {
      final rect = _rectOf(perch.context);
      if (rect == null) continue;
      final top = perch.widget.side == PerchSide.top;
      final along = top
          ? ((at.dx - rect.left) / rect.width).clamp(0.08, 0.92)
          : ((at.dy - rect.top) / rect.height).clamp(0.2, 0.8);
      final spot = _Spot(perch, along.toDouble());
      final feet = _feetAt(spot);
      if (feet == null) continue;
      final far = (feet - at).distance;
      if (far < near) {
        near = far;
        best = spot;
      }
    }
    _placed = true;
    _rest(best);
  }

  /// Where its feet are in this frame, and how big it is.
  (Offset, double) _where() {
    if (_held case final held?) {
      // Held by the back, its feet below the finger.
      _last = held + const Offset(0, 34);
      _lastSize += (84 - _lastSize) * 0.2;
    } else if (_spot case final spot?) {
      _last = _feetAt(spot) ?? _last;
      _lastSize = spot.size;
    } else if (_aim case final aim? when _fly.isAnimating) {
      final t = Curves.easeInOutSine.transform(_fly.value);
      final to = aim();
      final lift = math.min(110, (to - _from).distance * 0.28);
      _last =
          Offset.lerp(_from, to, t)! -
          Offset(0, lift * math.sin(math.pi * _fly.value));
      _lastSize = _fromSize + (_aimSize - _fromSize) * t;
    }
    final hop = _hop.isAnimating
        ? math.sin(_hop.value * math.pi) * _lastSize * 0.22
        : 0.0;
    return (_last - Offset(0, hop), _lastSize);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final resting = _spot != null && _held == null;
    final clings = resting && _spot!.clings;
    final pose = resting && _asleep && _says == null
        ? ParrotPose.sleeping
        : _pose;
    final says = _says;
    return IgnorePointer(
      ignoring: widget.away,
      child: AnimatedOpacity(
        opacity: widget.away ? 0 : 1,
        duration: Motion.quick,
        child: Flow(
          clipBehavior: Clip.none,
          delegate: _LayerFlow(
            where: _where,
            base: _base,
            facesLeft: _facesLeft,
            clings: clings,
            top: widget.page.top,
            repaint: _redraw,
          ),
          children: [
            Semantics(
              button: true,
              label: 'JodJang',
              onTap: () => _say(widget.remark()),
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick().ignore();
                  _say(widget.remark());
                },
                onPanStart: _pickUp,
                onPanUpdate: _drag,
                onPanEnd: (_) => _letGo(),
                onPanCancel: _letGo,
                child: Parrot(
                  size: _base,
                  pose: pose,
                  facesLeft: _facesLeft,
                  clinging: clings,
                  coin: _coin,
                  look: resting ? _look : Offset.zero,
                ),
              ),
            ),
            IgnorePointer(
              child: AnimatedScale(
                scale: says == null ? 0 : 1,
                alignment: _facesLeft
                    ? Alignment.bottomRight
                    : Alignment.bottomLeft,
                duration: _still ? Duration.zero : Motion.quick,
                curve: Motion.curve,
                child: _Bubble(says ?? '', tailRight: _facesLeft),
              ),
            ),
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: pose == ParrotPose.sleeping ? 1 : 0,
                duration: Motion.move,
                child: Text(
                  'z z z',
                  textScaler: TextScaler.noScaling,
                  style: context.type.titleMedium!.copyWith(
                    color: c.textSoft,
                    letterSpacing: 2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What it says.
class _Bubble extends StatefulWidget {
  const _Bubble(this.text, {required this.tailRight});

  final String text;
  final bool tailRight;

  @override
  State<_Bubble> createState() => _BubbleState();
}

class _BubbleState extends State<_Bubble> {
  /// Kept while the bubble closes.
  late String _text = widget.text;

  @override
  void didUpdateWidget(_Bubble old) {
    super.didUpdateWidget(old);
    if (widget.text.isNotEmpty) _text = widget.text;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const round = Radius.circular(Corner.m);
    const tail = Radius.circular(4);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: c.main,
        borderRadius: BorderRadius.only(
          topLeft: round,
          topRight: round,
          bottomLeft: widget.tailRight ? round : tail,
          bottomRight: widget.tailRight ? tail : round,
        ),
      ),
      child: Text(
        _text,
        style: context.type.bodyMedium!.copyWith(color: AppColors.night.text),
      ),
    );
  }
}

/// Places the parrot while painting, after everything it stands on has been
/// laid out, so it never trails behind a scrolling page.
class _LayerFlow extends FlowDelegate {
  _LayerFlow({
    required this.where,
    required this.base,
    required this.facesLeft,
    required this.clings,
    required this.top,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final (Offset, double) Function() where;
  final double base;
  final bool facesLeft;
  final bool clings;
  final double top;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      switch (i) {
        0 => BoxConstraints.tight(Size.square(base)),
        1 => BoxConstraints(maxWidth: math.min(260, constraints.maxWidth - 32)),
        _ => const BoxConstraints(),
      };

  @override
  void paintChildren(FlowPaintingContext context) {
    final (at, size) = where();
    if (at == Offset.zero) return;
    final hold = clings ? Parrot.grip : Parrot.feet;
    final corner =
        at - Offset(size * (facesLeft ? 1 - hold.dx : hold.dx), size * hold.dy);
    final screen = context.size;

    final zzz = context.getChildSize(2)!;
    context.paintChild(
      2,
      transform: Matrix4.translationValues(
        (corner.dx + size * (facesLeft ? 0.1 : 0.62)).clamp(
          4.0,
          math.max(4, screen.width - zzz.width - 4),
        ),
        corner.dy + size * 0.02 - zzz.height,
        0,
      ),
    );
    context.paintChild(
      0,
      transform: Matrix4.translationValues(corner.dx, corner.dy, 0)
        ..scaleByDouble(size / base, size / base, 1, 1),
    );
    final bubble = context.getChildSize(1)!;
    final x = facesLeft
        ? corner.dx + size * 0.42 - bubble.width
        : corner.dx + size * 0.6;
    context.paintChild(
      1,
      transform: Matrix4.translationValues(
        x.clamp(Space.s, math.max(Space.s, screen.width - bubble.width - 8)),
        math.max(top, corner.dy + size * 0.1 - bubble.height),
        0,
      ),
    );
  }

  @override
  bool shouldRepaint(_LayerFlow old) =>
      old.facesLeft != facesLeft || old.clings != clings || old.top != top;

  @override
  bool shouldRelayout(_LayerFlow old) => false;
}
