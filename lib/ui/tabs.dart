import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'effects.dart';
import 'press.dart';

/// One tab at the top of a place, with the smaller tabs inside it.
class PlaceTab {
  const PlaceTab({
    required this.label,
    required this.builder,
    this.icon,
    this.subs = const [],
    this.firstSub = 0,
    this.beside,
  });

  final String label;

  /// Shown instead of the label, which is then only read out.
  final IconData? icon;

  /// Labels of the sub-tabs. Empty for none.
  final List<String> subs;
  final int firstSub;

  /// Something at the end of the line of sub-tabs, for the open one.
  final Widget Function(int sub)? beside;

  /// Builds the content for a sub-tab. Gets 0 when there are none.
  final Widget Function(int sub) builder;
}

/// A place in the app: tabs at the top with a coral line under the open one,
/// sub-tabs below them, then the content. Swiping moves between the top tabs. The number of top
/// tabs has to stay the same; give another place another key.
class PlaceTabs extends StatefulWidget {
  const PlaceTabs({
    super.key,
    required this.tabs,
    required this.index,
    required this.onChanged,
  });

  final List<PlaceTab> tabs;
  final int index;
  final ValueChanged<int> onChanged;

  /// Goes to another tab of the place [context] is in, with [sub] open. Its
  /// usual sub-tab opens when there is none of that name.
  static void open(BuildContext context, int tab, {required String sub}) =>
      context.findAncestorStateOfType<_PlaceTabsState>()?._open(tab, sub);

  @override
  State<PlaceTabs> createState() => _PlaceTabsState();
}

class _PlaceTabsState extends State<PlaceTabs>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(
    length: widget.tabs.length,
    initialIndex: widget.index.clamp(0, widget.tabs.length - 1),
    animationDuration: Motion.move,
    vsync: this,
  )..addListener(_report);

  /// The chosen sub-tab of each tab, by name: sub-tabs can come and go, and
  /// the others must not take over each other's place.
  final _subs = <int, String>{};

  void _open(int tab, String sub) {
    setState(() => _subs[tab] = sub);
    widget.onChanged(tab);
  }

  void _report() {
    if (!_tabs.indexIsChanging && _tabs.index != widget.index) {
      widget.onChanged(_tabs.index);
    }
  }

  @override
  void didUpdateWidget(PlaceTabs old) {
    super.didUpdateWidget(old);
    assert(old.tabs.length == widget.tabs.length, 'a place keeps its tabs');
    if (widget.index != old.index && widget.index != _tabs.index) {
      _tabs.animateTo(widget.index);
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox(height: MediaQuery.paddingOf(context).top + Space.s),
      _TabStrip(tabs: widget.tabs, controller: _tabs),
      Expanded(
        child: TabBarView(
          controller: _tabs,
          children: [for (final (i, tab) in widget.tabs.indexed) _page(i, tab)],
        ),
      ),
    ],
  );

  Widget _page(int i, PlaceTab tab) {
    final chosen = tab.subs.indexOf(_subs[i] ?? '');
    final sub = chosen < 0 ? tab.firstSub : chosen;
    // The space at the top of the screen is already used by the tabs.
    final content = MediaQuery.removePadding(
      context: context,
      removeTop: true,
      child: tab.builder(sub),
    );
    if (tab.subs.isEmpty) return content;
    return Column(
      children: [
        const SizedBox(height: Space.s),
        Row(
          children: [
            Expanded(
              child: _SubTabs(
                labels: tab.subs,
                index: sub,
                onChanged: (s) => setState(() => _subs[i] = tab.subs[s]),
              ),
            ),
            if (tab.beside case final beside?)
              Padding(
                padding: const EdgeInsets.only(right: Space.m),
                child: beside(sub),
              ),
          ],
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: Effects.span(context, Motion.move),
            switchInCurve: Motion.curve,
            transitionBuilder: slideIn,
            // A short page would sit in the middle otherwise.
            layoutBuilder: (current, old) =>
                Stack(fit: StackFit.expand, children: [...old, ?current]),
            child: KeyedSubtree(key: ValueKey(tab.subs[sub]), child: content),
          ),
        ),
      ],
    );
  }
}

/// New content rises a little as it appears. What it replaces is gone at once,
/// so the two are never mixed up.
Widget slideIn(Widget child, Animation<double> animation) => AnimatedBuilder(
  animation: animation,
  child: child,
  builder: (_, child) => animation.status == AnimationStatus.reverse
      ? const SizedBox.shrink()
      : Opacity(
          opacity: animation.value,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - animation.value)),
            child: child,
          ),
        ),
);

/// The names of the tabs. A coral line runs along to the open one.
class _TabStrip extends StatefulWidget {
  const _TabStrip({required this.tabs, required this.controller});

  final List<PlaceTab> tabs;
  final TabController controller;

  @override
  State<_TabStrip> createState() => _TabStripState();
}

class _TabStripState extends State<_TabStrip> {
  static const double _height = 44;
  static const double _side = 12;
  static const double _icon = 22;
  static const double _start = Space.xs;

  final _scroll = ScrollController();
  List<({double left, double right})> _spans = const [];
  double _viewport = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_reveal);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_reveal);
    _scroll.dispose();
    super.dispose();
  }

  void _reveal({bool jump = false}) {
    if (!_scroll.hasClients || widget.controller.index >= _spans.length) return;
    final span = _spans[widget.controller.index];
    final middle = (span.left + span.right - _viewport) / 2;
    final to = middle.clamp(0.0, _scroll.position.maxScrollExtent);
    if (jump) {
      _scroll.jumpTo(to);
    } else {
      _scroll.animateTo(to, duration: Motion.move, curve: Motion.curve);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = context.type.titleMedium!.copyWith(fontSize: 17);
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    var x = _start;
    _spans = [
      for (final tab in widget.tabs)
        () {
          if (tab.icon != null) {
            final span = (left: x, right: x + _icon + _side * 2);
            x = span.right;
            return span;
          }
          final text = TextPainter(
            text: TextSpan(text: tab.label, style: style),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
          )..layout();
          final span = (left: x, right: x + text.width.ceil() + _side * 2);
          text.dispose();
          x = span.right;
          return span;
        }(),
    ];
    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, box) {
          if (_viewport != box.maxWidth) {
            // New, turned or resized: the open tab may be out of sight.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _reveal(jump: true);
            });
            _viewport = box.maxWidth;
          }
          final animation = widget.controller.animation!;
          return ClipRect(
            clipper: const _Sides(),
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: SizedBox(
                width: math.max(x + _start, _viewport),
                child: AnimatedBuilder(
                  animation: animation,
                  builder: (context, _) {
                    final at = animation.value.clamp(0.0, _spans.length - 1.0);
                    return CustomPaint(
                      painter: _LinePainter(
                        spans: _spans,
                        at: at,
                        inset: _side,
                        color: c.coral,
                      ),
                      child: Stack(
                        children: [
                          for (final (i, tab) in widget.tabs.indexed)
                            Positioned(
                              left: _spans[i].left,
                              width: _spans[i].right - _spans[i].left,
                              top: 0,
                              bottom: 0,
                              child: Press(
                                style: PressStyle.marks,
                                selected: widget.controller.index == i,
                                onTap: () => widget.controller.animateTo(i),
                                label: tab.icon == null ? null : tab.label,
                                child: Center(
                                  child: () {
                                    final ink = Color.lerp(
                                      c.text,
                                      c.textSoft,
                                      (at - i).abs().clamp(0, 1).toDouble(),
                                    );
                                    if (tab.icon case final icon?) {
                                      return Icon(
                                        icon,
                                        size: _icon,
                                        color: ink,
                                      );
                                    }
                                    return Text(
                                      tab.label,
                                      textScaler: scaler,
                                      maxLines: 1,
                                      softWrap: false,
                                      overflow: TextOverflow.visible,
                                      style: style.copyWith(color: ink),
                                    );
                                  }(),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Cuts off what is scrolled out to the sides, which can be beside another
/// pane. What a press draws may go above and below.
class _Sides extends CustomClipper<Rect> {
  const _Sides();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, -size.height, size.width, size.height * 2);

  @override
  bool shouldReclip(_Sides old) => false;
}

class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.spans,
    required this.at,
    required this.inset,
    required this.color,
  });

  final List<({double left, double right})> spans;

  /// Which tab is open. Between two whole numbers while moving.
  final double at;
  final double inset;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final a = spans[at.floor()];
    final b = spans[at.ceil()];
    final t = at - at.floor();
    // The front end leads and the back end follows, so the line stretches.
    final lead = Curves.easeOut.transform(t);
    final follow = Curves.easeIn.transform(t);
    canvas.drawRRect(
      RRect.fromLTRBR(
        a.left + (b.left - a.left) * follow + inset,
        size.height - 7,
        a.right + (b.right - a.right) * lead - inset,
        size.height - 3,
        const Radius.circular(2),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.at != at || old.color != color || old.spans != spans;
}

class _SubTabs extends StatelessWidget {
  const _SubTabs({
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Align(
      alignment: Alignment.centerLeft,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: 4),
        child: Row(
          children: [
            for (final (i, label) in labels.indexed)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Press(
                  style: PressStyle.wave,
                  selected: i == index,
                  color: i == index ? c.main : c.surface,
                  radius: 18,
                  onTap: () => onChanged(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Text(
                      label,
                      style: context.type.labelLarge!.copyWith(
                        fontSize: 14,
                        color: i == index ? AppColors.night.text : c.textSoft,
                      ),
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
