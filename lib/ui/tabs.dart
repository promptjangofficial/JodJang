import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// One tab at the top of a place, with the smaller tabs inside it.
class PlaceTab {
  const PlaceTab({
    required this.label,
    required this.builder,
    this.subs = const [],
    this.firstSub = 0,
  });

  final String label;

  /// Labels of the sub-tabs. Empty for none.
  final List<String> subs;
  final int firstSub;

  /// Builds the content for a sub-tab. Gets 0 when there are none.
  final Widget Function(int sub) builder;
}

/// A place in the app: tabs like a browser's at the top, sub-tabs below them,
/// then the content. Swiping moves between the top tabs.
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

  @override
  State<PlaceTabs> createState() => _PlaceTabsState();
}

class _PlaceTabsState extends State<PlaceTabs> with TickerProviderStateMixin {
  late TabController _tabs = _controller();
  late final Map<int, int> _subs = {
    for (final (i, t) in widget.tabs.indexed) i: t.firstSub,
  };

  TabController _controller() => TabController(
    length: widget.tabs.length,
    initialIndex: widget.index.clamp(0, widget.tabs.length - 1),
    animationDuration: Motion.move,
    vsync: this,
  )..addListener(_report);

  void _report() {
    if (!_tabs.indexIsChanging && _tabs.index != widget.index) {
      widget.onChanged(_tabs.index);
    }
  }

  @override
  void didUpdateWidget(PlaceTabs old) {
    super.didUpdateWidget(old);
    if (old.tabs.length != widget.tabs.length) {
      _tabs.dispose();
      _tabs = _controller();
    } else if (widget.index != old.index && widget.index != _tabs.index) {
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
      _TabStrip(
        labels: [for (final t in widget.tabs) t.label],
        controller: _tabs,
      ),
      Expanded(
        child: TabBarView(
          controller: _tabs,
          children: [for (final (i, tab) in widget.tabs.indexed) _page(i, tab)],
        ),
      ),
    ],
  );

  Widget _page(int i, PlaceTab tab) {
    final sub = tab.subs.isEmpty
        ? 0
        : (_subs[i] ?? 0).clamp(0, tab.subs.length - 1);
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
        _SubTabs(
          labels: tab.subs,
          index: sub,
          onChanged: (s) => setState(() => _subs[i] = s),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: Motion.quick,
            child: KeyedSubtree(key: ValueKey(sub), child: content),
          ),
        ),
      ],
    );
  }
}

/// Browser tabs. The chosen one opens into the page below: the line under the
/// strip runs up and around it.
class _TabStrip extends StatefulWidget {
  const _TabStrip({required this.labels, required this.controller});

  final List<String> labels;
  final TabController controller;

  @override
  State<_TabStrip> createState() => _TabStripState();
}

class _TabStripState extends State<_TabStrip> {
  static const double _height = 44;
  static const double _side = 20;
  static const double _start = Space.m;

  final _scroll = ScrollController();
  List<({double left, double right})> _spans = const [];
  double _viewport = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_reveal);
  }

  @override
  void didUpdateWidget(_TabStrip old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      widget.controller.addListener(_reveal);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_reveal);
    _scroll.dispose();
    super.dispose();
  }

  void _reveal() {
    if (!_scroll.hasClients || widget.controller.index >= _spans.length) return;
    final span = _spans[widget.controller.index];
    final middle = (span.left + span.right - _viewport) / 2;
    _scroll.animateTo(
      middle.clamp(0, _scroll.position.maxScrollExtent),
      duration: Motion.move,
      curve: Motion.curve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = context.type.titleMedium!;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    var x = _start;
    _spans = [
      for (final label in widget.labels)
        () {
          final text = TextPainter(
            text: TextSpan(text: label, style: style),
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
          _viewport = box.maxWidth;
          final needed = x + _start;
          final width = needed > _viewport ? needed : _viewport;
          final animation = widget.controller.animation!;
          return SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: width,
              child: AnimatedBuilder(
                animation: animation,
                builder: (context, _) {
                  final at = animation.value.clamp(0, _spans.length - 1);
                  return CustomPaint(
                    painter: _StripPainter(
                      spans: _spans,
                      at: at.toDouble(),
                      light: c.light,
                    ),
                    child: Stack(
                      children: [
                        for (final (i, label) in widget.labels.indexed)
                          Positioned(
                            left: _spans[i].left,
                            width: _spans[i].right - _spans[i].left,
                            top: 0,
                            bottom: 0,
                            child: Semantics(
                              button: true,
                              selected: widget.controller.index == i,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => widget.controller.animateTo(i),
                                child: Center(
                                  child: Text(
                                    label,
                                    textScaler: scaler,
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.visible,
                                    style: style.copyWith(
                                      color: Color.lerp(
                                        c.text,
                                        c.textSoft,
                                        (at - i).abs().clamp(0, 1).toDouble(),
                                      ),
                                    ),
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
        },
      ),
    );
  }
}

class _StripPainter extends CustomPainter {
  const _StripPainter({
    required this.spans,
    required this.at,
    required this.light,
  });

  final List<({double left, double right})> spans;

  /// Which tab is open. Between two whole numbers while moving.
  final double at;
  final Color light;

  static const double _corner = 14;
  static const double _foot = 8;

  @override
  void paint(Canvas canvas, Size size) {
    final a = spans[at.floor()];
    final b = spans[at.ceil()];
    final t = at - at.floor();
    final left = a.left + (b.left - a.left) * t;
    final right = a.right + (b.right - a.right) * t;
    final h = size.height - 0.5;

    final tab = Path()
      ..moveTo(left - _foot, h)
      ..quadraticBezierTo(left, h, left, h - _foot)
      ..lineTo(left, _corner + 1)
      ..quadraticBezierTo(left, 1, left + _corner, 1)
      ..lineTo(right - _corner, 1)
      ..quadraticBezierTo(right, 1, right, _corner + 1)
      ..lineTo(right, h - _foot)
      ..quadraticBezierTo(right, h, right + _foot, h);
    canvas.drawPath(
      tab,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light.withValues(alpha: 0.15), light.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );

    final line = Path()
      ..moveTo(0, h)
      ..lineTo(left - _foot, h)
      ..addPath(tab, Offset.zero)
      ..moveTo(right + _foot, h)
      ..lineTo(size.width, h);
    final centre = (left + right) / 2;
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = RadialGradient(
          colors: [light.withValues(alpha: 0.5), light.withValues(alpha: 0.1)],
        ).createShader(Rect.fromCircle(center: Offset(centre, 0), radius: 220)),
    );
  }

  @override
  bool shouldRepaint(_StripPainter old) =>
      old.at != at || old.light != light || old.spans != spans;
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
        padding: const EdgeInsets.symmetric(horizontal: Space.m),
        child: Row(
          children: [
            for (final (i, label) in labels.indexed)
              Semantics(
                button: true,
                selected: i == index,
                child: InkWell(
                  onTap: () => onChanged(i),
                  borderRadius: BorderRadius.circular(18),
                  child: AnimatedContainer(
                    duration: Motion.quick,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: i == index
                          ? c.light.withValues(alpha: 0.14)
                          : c.light.withValues(alpha: 0),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      label,
                      style: context.type.labelLarge!.copyWith(
                        fontSize: 14,
                        color: i == index ? c.text : c.textSoft,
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
