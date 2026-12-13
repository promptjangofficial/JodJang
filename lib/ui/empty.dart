import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// What a list shows before there is anything in it: what belongs here and
/// how to get started.
class Empty extends StatelessWidget {
  const Empty({super.key, required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Space.l),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: context.type.titleMedium),
          const SizedBox(height: Space.xs),
          Text(
            body,
            style: context.type.bodyMedium!.copyWith(
              color: context.colors.textSoft,
            ),
          ),
        ],
      ),
    ),
  );
}
