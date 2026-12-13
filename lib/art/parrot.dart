import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import 'drawing.dart';

/// How the parrot holds itself. The same poses as on promptjang.com: each is
/// a set of turns of its joints, so changing pose eases every part into place.
enum ParrotPose { perched, looking, flapping, flying, sleeping, talking }

/// Turns of the joints in degrees, and a few sizes.
@immutable
class _Joints {
  const _Joints({
    this.bird = 0,
    this.tail = 0,
    this.feet = 1,
    this.feetTurn = 0,
    this.wing = 0,
    this.wingSize = 1,
    this.head = 0,
    this.shut = 0,
    this.jaw = 0,
    this.bill = 0,
    this.gaze = Offset.zero,
  });

  static const poses = {
    ParrotPose.perched: _Joints(),
    ParrotPose.looking: _Joints(head: -24, gaze: Offset(1.5, -1.5)),
    ParrotPose.flapping: _Joints(wing: 78, head: -6),
    ParrotPose.flying: _Joints(
      bird: 48,
      wing: 96,
      wingSize: 1.25,
      tail: -14,
      head: -30,
      feet: 0,
    ),
    ParrotPose.sleeping: _Joints(head: 14, shut: 1),
    ParrotPose.talking: _Joints(jaw: 32, bill: -10, head: -5),
  };

  final double bird;
  final double tail;
  final double feet;
  final double feetTurn;
  final double wing;
  final double wingSize;
  final double head;

  /// 1 when the eye is shut.
  final double shut;
  final double jaw;
  final double bill;
  final Offset gaze;

  /// Holding on to a wall in front of it instead of standing.
  _Joints clinging() => _Joints(
    bird: bird - 20,
    tail: tail - 8,
    feet: feet,
    feetTurn: -70,
    wing: wing,
    wingSize: wingSize,
    head: head - 14,
    shut: shut,
    jaw: jaw,
    bill: bill,
    gaze: gaze,
  );

  static _Joints lerp(_Joints a, _Joints b, double t) {
    double mix(double x, double y) => x + (y - x) * t;
    return _Joints(
      bird: mix(a.bird, b.bird),
      tail: mix(a.tail, b.tail),
      feet: mix(a.feet, b.feet),
      feetTurn: mix(a.feetTurn, b.feetTurn),
      wing: mix(a.wing, b.wing),
      wingSize: mix(a.wingSize, b.wingSize),
      head: mix(a.head, b.head),
      shut: mix(a.shut, b.shut),
      jaw: mix(a.jaw, b.jaw),
      bill: mix(a.bill, b.bill),
      gaze: Offset.lerp(a.gaze, b.gaze, t)!,
    );
  }
}

/// The parrot of PromptJang. Between poses it stands still and does something
/// small now and then, so a resting screen costs no battery.
class Parrot extends StatefulWidget {
  const Parrot({
    super.key,
    this.size = 96,
    this.pose = ParrotPose.perched,
    this.facesLeft = false,
    this.clinging = false,
    this.coin = false,
    this.look = Offset.zero,
    this.alive = true,
  });

  final double size;
  final ParrotPose pose;
  final bool facesLeft;
  final bool clinging;

  /// Whether it carries a coin in its feet.
  final bool coin;

  /// Where something interesting is: -1 to 1 each way, seen from its head.
  final Offset look;

  /// False keeps it perfectly still.
  final bool alive;

  /// Where its feet are in its drawing, and where it grips a wall, as parts of
  /// its size.
  static const feet = Offset(0.494, 0.8);
  static const grip = Offset(0.64, 0.6);

  @override
  State<Parrot> createState() => _ParrotState();
}

class _ParrotState extends State<Parrot> with TickerProviderStateMixin {
  late final _change = AnimationController(
    vsync: this,
    duration: Motion.move,
    value: 1,
  );
  late final _beat = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  /// Something small it does while resting, from 0 to 1.
  late final _idle = AnimationController(vsync: this);
  late final _turn = AnimationController(
    vsync: this,
    duration: Motion.quick,
    value: widget.facesLeft ? 1 : 0,
  );
  _Habit _habit = _Habit.blink;
  Timer? _next;
  final _random = math.Random();

  late _Joints _from = _target;
  late _Joints _to = _target;

  bool get _still =>
      !widget.alive ||
      MediaQuery.maybeDisableAnimationsOf(context) == true ||
      !TickerMode.valuesOf(context).enabled;

  _Joints get _target {
    final pose = _Joints.poses[widget.pose]!;
    final look = widget.look;
    final looking = _Joints(
      bird: pose.bird,
      tail: pose.tail,
      feet: pose.feet,
      feetTurn: pose.feetTurn,
      wing: pose.wing,
      wingSize: pose.wingSize,
      head: pose.head + look.dy * 16,
      shut: pose.shut,
      jaw: pose.jaw,
      bill: pose.bill,
      gaze: pose.gaze + look * 2.2,
    );
    return widget.clinging ? looking.clinging() : looking;
  }

  _Joints get _now =>
      _Joints.lerp(_from, _to, Motion.curve.transform(_change.value));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _live();
  }

  @override
  void didUpdateWidget(Parrot old) {
    super.didUpdateWidget(old);
    if (old.pose != widget.pose ||
        old.look != widget.look ||
        old.clinging != widget.clinging) {
      _from = _now;
      _to = _target;
      if (_still) {
        _change.value = 1;
      } else {
        _change.forward(from: 0);
      }
    }
    if (old.facesLeft != widget.facesLeft) {
      _turn.animateTo(
        widget.facesLeft ? 1 : 0,
        duration: _still ? Duration.zero : null,
      );
    }
    _live();
  }

  /// Starts and stops what goes on by itself.
  void _live() {
    final beating =
        widget.pose == ParrotPose.flying || widget.pose == ParrotPose.flapping;
    if (beating && !_still) {
      if (!_beat.isAnimating) _beat.repeat();
    } else if (_beat.isAnimating) {
      // Finish the beat rather than stop in the middle of it.
      _beat.forward();
    }
    _next?.cancel();
    if (_still || beating || widget.pose == ParrotPose.sleeping) return;
    _next = Timer(Duration(milliseconds: 1800 + _random.nextInt(3600)), () {
      if (!mounted || _still) return;
      _habit = _Habit.values[_random.nextInt(_Habit.values.length)];
      _idle
        ..duration = _habit.length
        ..forward(from: 0).whenComplete(() {
          if (mounted) _live();
        });
    });
  }

  @override
  void dispose() {
    _next?.cancel();
    _change.dispose();
    _beat.dispose();
    _idle.dispose();
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _ParrotPainter(
        joints: () => _now,
        beat: _beat,
        idle: _idle,
        habit: () => _idle.isAnimating ? _habit : null,
        turn: _turn,
        coin: widget.coin,
        repaint: Listenable.merge([_change, _beat, _idle, _turn]),
      ),
    ),
  );
}

enum _Habit {
  blink(Duration(milliseconds: 220)),
  nod(Duration(milliseconds: 900)),
  tail(Duration(milliseconds: 1300)),
  ruffle(Duration(milliseconds: 620));

  const _Habit(this.length);

  final Duration length;
}

class _ParrotPainter extends CustomPainter {
  _ParrotPainter({
    required this.joints,
    required this.beat,
    required this.idle,
    required this.habit,
    required this.turn,
    required this.coin,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final _Joints Function() joints;
  final Animation<double> beat;
  final Animation<double> idle;
  final _Habit? Function() habit;
  final Animation<double> turn;
  final bool coin;

  static Paint _fill(Color color) => Paint()..color = color;
  static final _red = _fill(Dye.coral);
  static final _redDeep = _fill(Dye.coralDeep);
  static final _yellow = _fill(Dye.yellow);
  static final _sky = _fill(Dye.sky);
  static final _blue = _fill(Dye.blue);
  static final _cream = _fill(Dye.cream);
  static final _slate = _fill(Dye.slate);
  static final _orange = _fill(Dye.orange);
  static final _navy = _fill(Dye.navy);

  static final _wing = [
    (
      parsePath(
        'M62 70C78 66 90 80 84 98C80 112 66 124 54 128C52 112 50 84 62 70Z',
      ),
      _redDeep,
    ),
    (
      parsePath(
        'M57 93C69 88 81 92 84.5 99C80 112 66 124 54 128C53 116 54 103 57 93Z',
      ),
      _yellow,
    ),
    (
      parsePath(
        'M55.5 107C65 102 75 106 80 110.5C74 118 64 125 54 128C53.5 120 54 113 55.5 107Z',
      ),
      _sky,
    ),
    (
      parsePath(
        'M54.5 117C61 113.5 68 115 72.5 118C67 122.5 60 126 54 128C53.7 124 54 120 54.5 117Z',
      ),
      _blue,
    ),
  ];
  static final _beakLower = parsePath(
    'M98 56C104 54 110 56 111 61C110 67 104 70 98 67Z',
  );
  static final _beakUpper = parsePath(
    'M99 37C114 34 126 45 123 58C122 65 117 70 111 71C114 63 110 56 99 56Z',
  );

  static void _around(Canvas canvas, double x, double y, double degrees) =>
      canvas
        ..translate(x, y)
        ..rotate(degrees * math.pi / 180)
        ..translate(-x, -y);

  static void _feather(
    Canvas canvas,
    Offset at,
    double turn,
    Size size,
    Paint paint,
  ) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(turn * math.pi / 180)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-size.width / 2, 0, size.width, size.height),
          Radius.circular(size.width / 2),
        ),
        paint,
      )
      ..restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final j = joints();
    final t = idle.value;
    // Up and back down once, and back and forth once.
    final once = math.sin(t * math.pi);
    final twice = math.sin(t * math.pi * 2);
    final doing = habit();
    final flap = beat.value == 0 ? 0.0 : math.sin(beat.value * math.pi * 2);

    canvas
      ..save()
      ..scale(size.width / 160);
    // Turning round narrows it on the way, like something flat being turned.
    canvas
      ..translate(80, 0)
      ..scale(1 - 2 * turn.value, 1)
      ..translate(-80, 0);
    _around(canvas, 76, 92, j.bird);

    canvas.save();
    _around(canvas, 66, 108, j.tail + (doing == _Habit.tail ? twice * 9 : 0));
    _feather(canvas, const Offset(64, 106), 30, const Size(11, 46), _blue);
    _feather(canvas, const Offset(66, 106), 19, const Size(12, 56), _red);
    _feather(canvas, const Offset(69, 106), 8, const Size(11, 44), _sky);
    canvas.restore();

    if (j.feet > 0.01) {
      canvas.save();
      if (j.feetTurn != 0) {
        canvas.translate(-12 * j.feetTurn / 70, 6 * j.feetTurn / 70);
      }
      _around(canvas, 79, 112, j.feetTurn);
      canvas
        ..translate(79, 112)
        ..scale(j.feet)
        ..translate(-79, -112);
      for (final x in const [70.0, 81.0]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, 116, 7, 12),
            const Radius.circular(3.5),
          ),
          _orange,
        );
      }
      canvas.restore();
    }

    if (coin) {
      canvas
        ..drawCircle(const Offset(84, 128), 13, _orange)
        ..drawCircle(const Offset(84, 128), 9, _yellow);
    }

    canvas.save();
    if (doing == _Habit.ruffle) {
      canvas
        ..translate(76, 122)
        ..scale(1 + once * 0.05, 1 + once * 0.03)
        ..translate(-76, -122);
    }
    _around(canvas, 76, 92, 10);
    canvas
      ..drawOval(
        Rect.fromCenter(center: const Offset(76, 92), width: 48, height: 62),
        _red,
      )
      ..restore();

    canvas.save();
    _around(
      canvas,
      68,
      74,
      j.wing - flap * 38 + (doing == _Habit.ruffle ? once * 16 : 0),
    );
    canvas
      ..translate(68, 74)
      ..scale(j.wingSize)
      ..translate(-68, -74);
    for (final (path, paint) in _wing) {
      canvas.drawPath(path, paint);
    }
    canvas.restore();

    _around(canvas, 82, 64, j.head + (doing == _Habit.nod ? once * -15 : 0));
    canvas
      ..drawCircle(const Offset(86, 50), 21, _red)
      ..drawOval(
        Rect.fromCenter(center: const Offset(92, 50), width: 24, height: 26),
        _cream,
      );
    canvas.save();
    _around(canvas, 99, 56, j.jaw);
    canvas
      ..drawPath(_beakLower, _slate)
      ..restore()
      ..save();
    _around(canvas, 99, 56, j.bill);
    canvas
      ..drawPath(_beakUpper, _yellow)
      ..restore();
    final shut = doing == _Habit.blink ? math.max(j.shut, once) : j.shut;
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: const Offset(93, 47) + j.gaze,
          width: 7.2,
          height: 7.2 * (1 - 0.8 * shut),
        ),
        _navy,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ParrotPainter old) => old.coin != coin;
}
