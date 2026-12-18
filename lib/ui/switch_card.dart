import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'card.dart';

/// Something that is either on or off.
class SwitchCard extends StatelessWidget {
  const SwitchCard({
    super.key,
    required this.title,
    required this.body,
    required this.on,
    required this.onChanged,
  });

  final String title;
  final String body;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return FlatCard(
      onTap: () => onChanged(!on),
      child: MergeSemantics(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.type.titleMedium),
                  Text(body, style: context.type.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: Space.m),
            Switch(
              value: on,
              onChanged: onChanged,
              activeThumbColor: c.bg,
              activeTrackColor: c.coral,
              inactiveThumbColor: c.textSoft,
              inactiveTrackColor: c.bg,
              trackOutlineColor: WidgetStatePropertyAll(
                c.border.withValues(alpha: on ? 0 : 1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
