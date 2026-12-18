import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'card.dart';

/// Something that is either on or off.
class SwitchCard extends StatelessWidget {
  const SwitchCard({
    super.key,
    required this.title,
    this.body,
    this.leading,
    required this.on,
    required this.onChanged,
  });

  final String title;
  final String? body;

  /// Sits before the title, from the edge of the card on.
  final Widget? leading;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Read out as one switch, with its name.
    return MergeSemantics(
      child: FlatCard(
        onTap: () => onChanged(!on),
        // A title alone needs less room.
        padding: EdgeInsets.fromLTRB(
          leading == null ? Space.m : 0,
          body == null ? Space.s : Space.m,
          Space.m,
          body == null ? Space.s : Space.m,
        ),
        child: Row(
          children: [
            ?leading,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.type.titleMedium),
                  if (body case final body?)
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
