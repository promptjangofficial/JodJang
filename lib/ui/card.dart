import 'package:flutter/material.dart';

import '../art/parrot_stage.dart';
import '../theme/tokens.dart';
import 'effects.dart';
import 'press.dart';

/// The building block of every page: a flat panel. The parrot can be put down
/// on top of any of them.
class FlatCard extends StatelessWidget {
  const FlatCard({
    super.key,
    required this.child,
    this.title,
    this.trailing,
    this.onTap,
    this.padding = const EdgeInsets.all(Space.m),
    this.color,
  });

  final Widget child;
  final String? title;

  /// Sits at the end of the title line.
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? color;

  static const double radius = Corner.l;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fill = color ?? c.surface;
    Widget content = child;
    if (title != null) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // On a line of its own when large text leaves no room for both.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Space.s,
            children: [
              Text(title!, style: context.type.titleMedium),
              ?trailing,
            ],
          ),
          const SizedBox(height: Space.s),
          child,
        ],
      );
    }
    content = Padding(padding: padding, child: content);
    return Perch(
      child: onTap == null
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(radius),
              ),
              child: content,
            )
          : Press(
              onTap: onTap,
              style: PressStyle.marks,
              color: fill,
              radius: radius,
              child: content,
            ),
    );
  }
}

/// Makes one more of what the other cards show.
class AddCard extends StatelessWidget {
  const AddCard({
    super.key,
    required this.label,
    required this.onTap,
    this.detail,
  });

  final String label;

  /// What it is for, in smaller letters below.
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FlatCard(
    onTap: onTap,
    child: Row(
      children: [
        SizedBox.square(
          dimension: 42,
          child: Icon(Icons.add_rounded, color: context.colors.coral, size: 30),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: context.type.titleMedium),
              if (detail case final detail?)
                Text(detail, style: context.type.bodySmall),
            ],
          ),
        ),
      ],
    ),
  );
}

/// How far along something is: a thick flat line.
class ProgressLine extends StatelessWidget {
  const ProgressLine(this.value, {super.key, this.color, this.height = 10});

  /// From 0 to 1. Anything outside is drawn as empty or full.
  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final round = BorderRadius.circular(height / 2);
    return SizedBox(
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.border, borderRadius: round),
        child: TweenAnimationBuilder(
          tween: Tween<double>(
            begin: 0,
            end: value.isFinite ? value.clamp(0, 1) : 0,
          ),
          duration: Effects.span(context, Motion.long),
          curve: Motion.curve,
          builder: (_, v, _) => Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: v,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: round,
                  color: color ?? c.coral,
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
