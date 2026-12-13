import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// One choice out of a few. The chosen one is solid light.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = selected ? c.ground : c.text;
    return Semantics(
      selected: selected,
      button: true,
      child: AnimatedContainer(
        duration: Motion.quick,
        decoration: BoxDecoration(
          color: selected ? c.light : c.raised,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon case final icon?) ...[
                      Icon(icon, size: 18, color: color),
                      if (label.isNotEmpty) const SizedBox(width: Space.s),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.labelLarge!.copyWith(color: color),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Chips in one line that scrolls sideways when they do not fit.
class ChipLine extends StatelessWidget {
  const ChipLine({super.key, required this.children, this.edge = Space.m});

  final List<Widget> children;

  /// Room before the first and after the last chip.
  final double edge;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: EdgeInsets.symmetric(horizontal: edge),
    child: Row(
      children: [
        for (final (i, child) in children.indexed)
          Padding(
            padding: EdgeInsets.only(left: i == 0 ? 0 : Space.s),
            child: child,
          ),
      ],
    ),
  );
}
