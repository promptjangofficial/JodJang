import 'package:flutter/material.dart';

import '../art/pictures.dart';
import '../theme/tokens.dart';
import 'press.dart';

/// One choice out of a few. The chosen one is filled with the main colour.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.icon,
    this.picture,
    this.color,
  });

  final String label;
  final IconData? icon;

  /// A drawing instead of an icon.
  final String? picture;
  final bool selected;
  final VoidCallback onTap;

  /// What it looks like when not chosen. On a card this should be the page.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = selected ? AppColors.night.text : c.text;
    return Press(
      style: PressStyle.wave,
      selected: selected,
      color: selected ? c.main : color ?? c.surface,
      radius: 22,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (picture case final picture?)
                Art(picture, size: 24)
              else if (icon case final icon?)
                Icon(icon, size: 18, color: ink),
              if ((picture != null || icon != null) && label.isNotEmpty)
                const SizedBox(width: Space.s),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.labelLarge!.copyWith(color: ink),
                ),
              ),
            ],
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
