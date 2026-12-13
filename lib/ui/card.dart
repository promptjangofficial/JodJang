import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'glass.dart';

/// The building block of every page: a piece of polished stone with a lit
/// edge. Costs no blur, so a page can hold as many as it needs.
class OnyxCard extends StatelessWidget {
  const OnyxCard({
    super.key,
    required this.child,
    this.title,
    this.trailing,
    this.onTap,
    this.padding = const EdgeInsets.all(Space.m),
    this.behind,
  });

  final Widget child;
  final String? title;

  /// Sits at the end of the title line.
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  /// Drawn under the content, up to the edges of the card.
  final Widget? behind;

  static const double radius = 24;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = BorderRadius.circular(radius);
    Widget content = Padding(padding: padding, child: child);
    if (title != null) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              padding.left,
              padding.top,
              padding.right,
              0,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title!,
                    style: context.type.titleMedium!.copyWith(
                      color: c.textSoft,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          Padding(
            padding: padding.copyWith(top: Space.s),
            child: child,
          ),
        ],
      );
    }
    return ClipRRect(
      borderRadius: shape,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(c.slab, c.light, 0.07)!,
              c.slab,
              Color.lerp(c.slab, c.ground, 0.4)!,
            ],
            stops: const [0, 0.45, 1],
          ),
        ),
        child: CustomPaint(
          foregroundPainter: LitEdge(light: c.light, radius: radius),
          child: Stack(
            children: [
              if (behind case final behind?) Positioned.fill(child: behind),
              Material(
                type: MaterialType.transparency,
                child: onTap == null
                    ? content
                    : InkWell(onTap: onTap, child: content),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How far along something is, as a groove filled with light.
class ProgressLine extends StatelessWidget {
  const ProgressLine(this.value, {super.key, this.color});

  /// From 0 to 1. Anything outside is drawn as empty or full.
  final double value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fill = color ?? c.light;
    return SizedBox(
      height: 6,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.light.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(3),
        ),
        child: TweenAnimationBuilder(
          tween: Tween<double>(end: value.isFinite ? value.clamp(0, 1) : 0),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : Motion.move,
          curve: Motion.curve,
          builder: (_, v, _) => Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: v,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  gradient: LinearGradient(
                    colors: [fill.withValues(alpha: 0.55), fill],
                  ),
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
