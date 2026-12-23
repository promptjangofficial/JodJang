import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/pictures.dart';
import '../theme/tokens.dart';
import 'press.dart';

/// Things to choose from, as pictures with a name. At least four stand beside
/// each other.
class PictureGrid extends StatelessWidget {
  const PictureGrid({super.key, required this.children, this.edge = Space.m});

  final List<PictureChoice> children;

  /// Room at both sides.
  final double edge;

  /// Around each of them.
  static const double _gap = 3;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: math.max(0, edge - _gap)),
    child: LayoutBuilder(
      builder: (context, box) {
        // A hair less, or rounding could push the last one off its line.
        final width = box.maxWidth / math.max(4, box.maxWidth ~/ 92) - 0.01;
        return Wrap(
          children: [
            for (final child in children)
              SizedBox(
                width: width,
                child: Padding(
                  padding: const EdgeInsets.all(_gap),
                  child: child,
                ),
              ),
          ],
        );
      },
    ),
  );
}

class PictureChoice extends StatelessWidget {
  const PictureChoice({
    super.key,
    required this.picture,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String picture;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Press(
      selected: selected,
      color: selected ? c.coralSoft : c.surface,
      border: selected ? c.coral : c.coral.withValues(alpha: 0),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Column(
          children: [
            Art(picture, size: 42, tinted: true),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: context.type.labelMedium!.copyWith(
                  color: selected ? c.text : c.textSoft,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
