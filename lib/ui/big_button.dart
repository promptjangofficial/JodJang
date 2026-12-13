import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'press.dart';

/// The one main action: a wide coral button.
class BigButton extends StatelessWidget {
  const BigButton({super.key, required this.label, required this.onTap});

  final String label;

  /// Null while there is nothing to do yet.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final on = onTap != null;
    return Press(
      onTap: onTap,
      color: on ? c.coral : c.surface,
      radius: 27,
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: Space.l),
        child: Text(
          label,
          style: context.type.titleMedium!.copyWith(
            color: on ? c.onCoral : c.textSoft,
          ),
        ),
      ),
    );
  }
}
